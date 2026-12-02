import Darwin
import Foundation

/// Launches processes and streams their output.
///
/// Differences from LaraDeck's `ProcessManager` (from which the termination logic comes):
/// - the child is spawned with `posix_spawn` + `POSIX_SPAWN_SETPGROUP`, so it is the leader of
///   its own process group *before* it runs any code (LaraDeck calls `setpgid` after launch,
///   which can miss children forked in between);
/// - output is exposed as an `AsyncStream<ProcessEvent>` with stdout and stderr kept apart;
/// - no PTY: test runners do not need one (colors are disabled with flags). A PTY mode can be
///   added when an interactive tool needs it.
public enum ProcessRunner {
    /// Starts a process. Iterate `handle.events` to receive output; the stream always ends with
    /// `.exited`. If the consumer stops iterating, the process group is terminated.
    public static func start(_ spec: ProcessSpec) throws -> ProcessHandle {
        try ProcessHandle(spec: spec)
    }

    /// Stops every process started by this app (and their groups), synchronously: SIGTERM,
    /// up to `grace` to exit, then SIGKILL. Call it when the app quits so no test process is
    /// left orphaned.
    public static func terminateAllSynchronously(grace: TimeInterval = 2) {
        terminateSynchronously(LiveProcesses.shared.all(), grace: grace)
    }

    static func terminateSynchronously(_ pids: [Int32], grace: TimeInterval) {
        guard !pids.isEmpty else { return }
        for pid in pids { ProcessTree.signal(group: pid, signal: SIGTERM) }
        let deadline = Date().addingTimeInterval(grace)
        while Date() < deadline, pids.contains(where: { kill($0, 0) == 0 }) { usleep(50_000) }
        for pid in pids { ProcessTree.signal(group: pid, signal: SIGKILL) }
    }

    /// Runs a short command to completion and collects its output.
    public static func capture(_ spec: ProcessSpec) async throws -> CapturedOutput {
        let handle = try start(spec)
        var out = Data(), err = Data()
        var result: ProcessResult?
        await withTaskCancellationHandler {
            for await event in handle.events {
                switch event {
                case .stdout(let d): out.append(d)
                case .stderr(let d): err.append(d)
                case .exited(let r): result = r
                case .started: break
                }
            }
        } onCancel: {
            handle.terminate()
        }
        return CapturedOutput(stdout: out, stderr: err,
                              result: result ?? ProcessResult(exitCode: nil, signal: nil, termination: .cancelled, duration: .zero))
    }
}

public struct CapturedOutput: Sendable {
    public var stdout: Data
    public var stderr: Data
    public var result: ProcessResult

    public var stdoutText: String { String(decoding: stdout, as: UTF8.self) }
    public var stderrText: String { String(decoding: stderr, as: UTF8.self) }
}

/// A running process. Thread-safe: all mutable state lives on a private serial queue.
public final class ProcessHandle: @unchecked Sendable {
    public let spec: ProcessSpec
    public let pid: Int32
    public let events: AsyncStream<ProcessEvent>

    private let queue = DispatchQueue(label: "DeckProcess.ProcessHandle")
    private let continuation: AsyncStream<ProcessEvent>.Continuation
    private let clock = ContinuousClock()
    private let startedAt: ContinuousClock.Instant

    // Queue-confined state.
    private var sources: [DispatchSourceRead] = []
    private var processSource: DispatchSourceProcess?
    private var openStreams = 2
    private var exitStatus: Int32?
    private var stopReason: ProcessResult.Termination?
    private var finished = false
    /// Keeps the handle alive until the child is reaped, even if the caller drops it:
    /// otherwise the exit would never be collected and the child would stay a zombie.
    private var keepAlive: ProcessHandle?

    init(spec: ProcessSpec) throws {
        try Self.validate(spec)
        self.spec = spec

        var outPipe: [Int32] = [0, 0], errPipe: [Int32] = [0, 0]
        guard pipe(&outPipe) == 0, pipe(&errPipe) == 0 else {
            throw ProcessError.spawnFailed(path: spec.executable, errno: errno)
        }

        var actions: posix_spawn_file_actions_t?
        posix_spawn_file_actions_init(&actions)
        defer { posix_spawn_file_actions_destroy(&actions) }
        posix_spawn_file_actions_addopen(&actions, 0, "/dev/null", O_RDONLY, 0)
        posix_spawn_file_actions_adddup2(&actions, outPipe[1], 1)
        posix_spawn_file_actions_adddup2(&actions, errPipe[1], 2)
        if let cwd = spec.workingDirectory {
            posix_spawn_file_actions_addchdir_np(&actions, cwd)
        }

        var attrs: posix_spawnattr_t?
        posix_spawnattr_init(&attrs)
        defer { posix_spawnattr_destroy(&attrs) }
        // New process group led by the child; close every other inherited fd; default signals.
        posix_spawnattr_setflags(&attrs, Int16(POSIX_SPAWN_SETPGROUP | POSIX_SPAWN_CLOEXEC_DEFAULT | POSIX_SPAWN_SETSIGDEF | POSIX_SPAWN_SETSIGMASK))
        posix_spawnattr_setpgroup(&attrs, 0)
        var defaultSignals = sigset_t()
        sigfillset(&defaultSignals)
        posix_spawnattr_setsigdefault(&attrs, &defaultSignals)
        var emptyMask = sigset_t()
        sigemptyset(&emptyMask)
        posix_spawnattr_setsigmask(&attrs, &emptyMask)

        let argv = [spec.executable] + spec.arguments
        let env = (spec.environment ?? ProcessInfo.processInfo.environment).map { "\($0.key)=\($0.value)" }
        var childPid: pid_t = 0
        let rc = withCStrings(argv) { cArgv in
            withCStrings(env) { cEnv in
                posix_spawn(&childPid, spec.executable, &actions, &attrs, cArgv, cEnv)
            }
        }
        close(outPipe[1])
        close(errPipe[1])
        guard rc == 0 else {
            close(outPipe[0])
            close(errPipe[0])
            throw ProcessError.spawnFailed(path: spec.executable, errno: rc)
        }

        pid = childPid
        startedAt = clock.now
        LiveProcesses.shared.insert(childPid)
        (events, continuation) = AsyncStream.makeStream(of: ProcessEvent.self, bufferingPolicy: .unbounded)
        continuation.yield(.started(pid: childPid))
        continuation.onTermination = { [weak self] reason in
            if case .cancelled = reason { self?.terminate() }
        }

        queue.sync {
            keepAlive = self
            sources = [read(outPipe[0], wrap: ProcessEvent.stdout), read(errPipe[0], wrap: ProcessEvent.stderr)]
            watchExit()
            if let timeout = spec.timeout {
                queue.asyncAfter(deadline: .now() + timeout.timeInterval) { [weak self] in
                    self?.stop(reason: .timedOut)
                }
            }
        }
    }

    /// Terminates the whole process group: SIGTERM, then SIGKILL after `terminationGrace`.
    /// Safe to call more than once and after the process has exited.
    public func terminate() {
        queue.async { self.stop(reason: .cancelled) }
    }

    // MARK: - Queue-confined

    private func read(_ fd: Int32, wrap: @escaping @Sendable (Data) -> ProcessEvent) -> DispatchSourceRead {
        _ = fcntl(fd, F_SETFL, fcntl(fd, F_GETFL) | O_NONBLOCK)
        let source = DispatchSource.makeReadSource(fileDescriptor: fd, queue: queue)
        let bufferSize = 64 * 1024
        source.setEventHandler { [weak self, weak source] in
            guard let self, let source else { return }
            var buffer = [UInt8](repeating: 0, count: bufferSize)
            while true {
                let n = Darwin.read(fd, &buffer, bufferSize)
                if n > 0 {
                    self.continuation.yield(wrap(Data(buffer[0..<n])))
                } else if n == 0 || (errno != EAGAIN && errno != EINTR) {
                    source.cancel()
                    return
                } else if errno == EAGAIN {
                    return
                }
            }
        }
        source.setCancelHandler { [weak self] in
            close(fd)
            guard let self else { return }
            self.openStreams -= 1
            self.finishIfDone()
        }
        source.resume()
        return source
    }

    private func watchExit() {
        let source = DispatchSource.makeProcessSource(identifier: pid, eventMask: .exit, queue: queue)
        source.setEventHandler { [weak self] in self?.reap() }
        source.resume()
        processSource = source
        reap() // The child may already have exited before the source was armed.
    }

    private func reap() {
        guard exitStatus == nil else { return }
        var status: Int32 = 0
        let r = waitpid(pid, &status, WNOHANG)
        guard r == pid else { return }
        exitStatus = status
        processSource?.cancel()
        // Children that inherited the pipes may keep them open after the leader exits:
        // do not wait for EOF forever.
        queue.asyncAfter(deadline: .now() + 2) { [weak self] in
            self?.sources.forEach { $0.cancel() }
        }
        finishIfDone()
    }

    private func stop(reason: ProcessResult.Termination) {
        guard !finished, stopReason == nil else { return }
        stopReason = reason
        ProcessTree.signal(group: pid, signal: SIGTERM)
        queue.asyncAfter(deadline: .now() + spec.terminationGrace.timeInterval) { [weak self] in
            guard let self else { return }
            // Kill anything left in the group even if the leader is gone.
            ProcessTree.signal(group: self.pid, signal: SIGKILL)
        }
    }

    private func finishIfDone() {
        guard !finished, openStreams == 0, let status = exitStatus else { return }
        finished = true
        let exited = (status & 0x7f) == 0
        let result = ProcessResult(
            exitCode: exited ? (status >> 8) & 0xff : nil,
            signal: exited ? nil : status & 0x7f,
            termination: stopReason ?? .exited,
            duration: clock.now - startedAt
        )
        LiveProcesses.shared.remove(pid)
        continuation.yield(.exited(result))
        continuation.finish()
        keepAlive = nil
    }

    // MARK: - Helpers

    private static func validate(_ spec: ProcessSpec) throws {
        guard spec.executable.hasPrefix("/") else { throw ProcessError.executableNotAbsolute(spec.executable) }
        guard FileManager.default.isExecutableFile(atPath: spec.executable) else {
            throw ProcessError.executableNotFound(spec.executable)
        }
        if let cwd = spec.workingDirectory {
            var isDir: ObjCBool = false
            guard FileManager.default.fileExists(atPath: cwd, isDirectory: &isDir), isDir.boolValue else {
                throw ProcessError.workingDirectoryNotFound(cwd)
            }
        }
    }
}

/// Process groups started by this app and not yet reaped.
final class LiveProcesses: @unchecked Sendable {
    static let shared = LiveProcesses()
    private let lock = NSLock()
    private var pids = Set<Int32>()

    func insert(_ pid: Int32) { lock.lock(); pids.insert(pid); lock.unlock() }
    func remove(_ pid: Int32) { lock.lock(); pids.remove(pid); lock.unlock() }
    func all() -> [Int32] { lock.lock(); defer { lock.unlock() }; return Array(pids) }
}

/// Signals a process group and its known descendants (covers children that left the group),
/// as LaraDeck's `signalProcessTrees` does.
enum ProcessTree {
    static func signal(group leader: Int32, signal: Int32) {
        let targets = descendants(of: leader)
        killpg(leader, signal)
        kill(leader, signal)
        for pid in targets { kill(pid, signal) }
    }

    /// Best-effort walk of the process table via `sysctl`.
    static func descendants(of root: Int32) -> [Int32] {
        var mib: [Int32] = [CTL_KERN, KERN_PROC, KERN_PROC_ALL, 0]
        var size = 0
        guard sysctl(&mib, UInt32(mib.count), nil, &size, nil, 0) == 0, size > 0 else { return [] }
        let count = size / MemoryLayout<kinfo_proc>.stride + 16
        var procs = [kinfo_proc](repeating: kinfo_proc(), count: count)
        size = count * MemoryLayout<kinfo_proc>.stride
        guard sysctl(&mib, UInt32(mib.count), &procs, &size, nil, 0) == 0 else { return [] }
        let actual = size / MemoryLayout<kinfo_proc>.stride

        var children: [Int32: [Int32]] = [:]
        for p in procs.prefix(actual) {
            children[p.kp_eproc.e_ppid, default: []].append(p.kp_proc.p_pid)
        }
        var result: [Int32] = []
        var queue = children[root] ?? []
        var seen: Set<Int32> = [root]
        while !queue.isEmpty {
            let pid = queue.removeFirst()
            guard seen.insert(pid).inserted else { continue }
            result.append(pid)
            queue.append(contentsOf: children[pid] ?? [])
        }
        return result
    }
}

extension Duration {
    var timeInterval: TimeInterval {
        let (s, attos) = components
        return TimeInterval(s) + TimeInterval(attos) / 1e18
    }
}

/// Builds a NULL-terminated `char *[]` that lives for the duration of `body`.
private func withCStrings<R>(_ strings: [String], _ body: (UnsafePointer<UnsafeMutablePointer<CChar>?>) -> R) -> R {
    let cStrings = strings.map { strdup($0) } + [nil]
    defer { cStrings.forEach { free($0) } }
    return cStrings.withUnsafeBufferPointer { body($0.baseAddress!) }
}
