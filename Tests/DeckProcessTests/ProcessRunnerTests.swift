import Darwin
import Foundation
import Testing
@testable import DeckProcess

private func sh(_ script: String, timeout: Duration? = nil, grace: Duration = .seconds(3),
                cwd: String? = nil, env: [String: String]? = nil) -> ProcessSpec {
    ProcessSpec(executable: "/bin/sh", arguments: ["-c", script], environment: env,
                workingDirectory: cwd, timeout: timeout, terminationGrace: grace)
}

private func isAlive(_ pid: Int32) -> Bool {
    kill(pid, 0) == 0
}

@Suite struct ProcessRunnerTests {
    @Test func capturesStdoutAndStderrSeparately() async throws {
        let out = try await ProcessRunner.capture(sh("echo hello; echo oops >&2; echo world"))
        #expect(out.stdoutText == "hello\nworld\n")
        #expect(out.stderrText == "oops\n")
        #expect(out.result.exitCode == 0)
        #expect(out.result.termination == .exited)
        #expect(out.result.succeeded)
    }

    @Test func reportsNonZeroExitCode() async throws {
        let out = try await ProcessRunner.capture(sh("exit 3"))
        #expect(out.result.exitCode == 3)
        #expect(out.result.termination == .exited)
        #expect(!out.result.succeeded)
    }

    @Test func eventsStartWithStartedAndEndWithExited() async throws {
        let handle = try ProcessRunner.start(sh("echo a"))
        var events: [ProcessEvent] = []
        for await e in handle.events { events.append(e) }
        #expect(events.first == .started(pid: handle.pid))
        guard case .exited(let r) = events.last else { Issue.record("last event is not .exited"); return }
        #expect(r.exitCode == 0)
    }

    @Test func passesWorkingDirectoryAndEnvironment() async throws {
        let dir = FileManager.default.temporaryDirectory.resolvingSymlinksInPath().path
        let out = try await ProcessRunner.capture(sh("pwd -P; echo $DECK_TEST", cwd: dir, env: ["DECK_TEST": "42"]))
        let lines = out.stdoutText.split(separator: "\n").map(String.init)
        #expect(lines.first.map { URL(fileURLWithPath: $0).resolvingSymlinksInPath().path } == dir)
        #expect(lines.last == "42")
    }

    @Test func argumentsAreNotInterpretedByAShell() async throws {
        let marker = FileManager.default.temporaryDirectory.appendingPathComponent("deck-injection-\(UUID())").path
        let out = try await ProcessRunner.capture(ProcessSpec(executable: "/bin/echo", arguments: ["; touch \(marker)", "$(id)"]))
        #expect(out.stdoutText == "; touch \(marker) $(id)\n")
        #expect(!FileManager.default.fileExists(atPath: marker))
    }

    @Test func largeOutputIsNotLost() async throws {
        let out = try await ProcessRunner.capture(sh("i=0; while [ $i -lt 20000 ]; do echo line$i; i=$((i+1)); done"))
        #expect(out.stdoutText.split(separator: "\n").count == 20000)
        #expect(out.stdoutText.hasSuffix("line19999\n"))
    }

    @Test func timeoutKillsTheProcess() async throws {
        let clock = ContinuousClock()
        let start = clock.now
        let out = try await ProcessRunner.capture(sh("sleep 30", timeout: .milliseconds(300), grace: .milliseconds(300)))
        #expect(out.result.termination == .timedOut)
        #expect(out.result.exitCode == nil)
        #expect(out.result.signal == SIGTERM)
        #expect(clock.now - start < .seconds(5))
    }

    @Test func terminateKillsTheWholeProcessGroupIncludingChildren() async throws {
        // The script starts a background child, prints its pid, then waits.
        let handle = try ProcessRunner.start(sh("sleep 60 & echo $!; wait", grace: .milliseconds(500)))
        var childPid: Int32?
        var result: ProcessResult?
        var splitter = LineSplitter()
        for await event in handle.events {
            switch event {
            case .stdout(let d):
                if let line = splitter.append(d).first, let pid = Int32(line) {
                    childPid = pid
                    #expect(isAlive(pid))
                    handle.terminate()
                }
            case .exited(let r): result = r
            default: break
            }
        }
        #expect(result?.termination == .cancelled)
        let child = try #require(childPid)
        try await Task.sleep(for: .milliseconds(200))
        #expect(!isAlive(child), "background child survived the stop")
    }

    @Test func childIgnoringSIGTERMIsKilledAfterGrace() async throws {
        let handle = try ProcessRunner.start(sh("trap '' TERM; echo ready; while true; do sleep 1; done", grace: .milliseconds(400)))
        var result: ProcessResult?
        for await event in handle.events {
            if case .stdout = event { handle.terminate() }
            if case .exited(let r) = event { result = r }
        }
        #expect(result?.termination == .cancelled)
        #expect(result?.signal == SIGKILL)
    }

    @Test func childRunsInItsOwnProcessGroup() async throws {
        let handle = try ProcessRunner.start(sh("sleep 5"))
        #expect(getpgid(handle.pid) == handle.pid)
        #expect(getpgid(handle.pid) != getpgrp())
        handle.terminate()
        for await _ in handle.events {}
    }

    @Test func droppingTheStreamTerminatesTheProcess() async throws {
        var pid: Int32 = 0
        do {
            let handle = try ProcessRunner.start(sh("sleep 60"))
            pid = handle.pid
            let task = Task { for await _ in handle.events {} }
            try await Task.sleep(for: .milliseconds(100))
            task.cancel()
            _ = await task.value
        }
        try await Task.sleep(for: .milliseconds(500))
        #expect(!isAlive(pid))
    }

    @Test func cancellingCaptureStopsTheProcess() async throws {
        let task = Task { try await ProcessRunner.capture(sh("sleep 60", grace: .milliseconds(200))) }
        try await Task.sleep(for: .milliseconds(200))
        task.cancel()
        let out = try await task.value
        #expect(out.result.termination == .cancelled)
    }

    @Test func terminateAllStopsEveryLiveProcess() async throws {
        let a = try ProcessRunner.start(sh("sleep 60 & wait"))
        let b = try ProcessRunner.start(sh("trap '' TERM; sleep 60"))
        try await Task.sleep(for: .milliseconds(100))
        #expect(Set(LiveProcesses.shared.all()).isSuperset(of: [a.pid, b.pid]))
        // Only these two: other tests run in parallel with their own processes.
        ProcessRunner.terminateSynchronously([a.pid, b.pid], grace: 0.3)
        for handle in [a, b] { for await _ in handle.events {} }
        #expect(!isAlive(a.pid) && !isAlive(b.pid))
        #expect(!LiveProcesses.shared.all().contains(a.pid))
    }

    @Test func rejectsInvalidSpecs() {
        #expect(throws: ProcessError.executableNotAbsolute("php")) { try ProcessRunner.start(ProcessSpec(executable: "php")) }
        #expect(throws: ProcessError.executableNotFound("/nope/php")) { try ProcessRunner.start(ProcessSpec(executable: "/nope/php")) }
        #expect(throws: ProcessError.workingDirectoryNotFound("/nope")) {
            try ProcessRunner.start(ProcessSpec(executable: "/bin/echo", workingDirectory: "/nope"))
        }
    }

    @Test func commandLineIsQuotedForCopy() {
        let spec = ProcessSpec(executable: "/usr/bin/php", arguments: ["vendor/bin/pest", "--filter", "it's a test", "a b"])
        #expect(spec.commandLine == #"/usr/bin/php vendor/bin/pest --filter 'it'\''s a test' 'a b'"#)
    }
}

@Suite struct LineSplitterTests {
    @Test func splitsAcrossChunksAndCRLF() {
        var s = LineSplitter()
        #expect(s.append(Data("ab".utf8)) == [])
        #expect(s.append(Data("c\r\nde\nf".utf8)) == ["abc", "de"])
        #expect(s.flush() == "f")
        #expect(s.flush() == nil)
    }

    @Test func keepsUTF8SequencesSplitAcrossChunks() {
        var s = LineSplitter()
        let bytes = Array("perché\n".utf8)
        let cut = bytes.count - 2 // in the middle of "é"
        #expect(s.append(Data(bytes[..<cut])) == [])
        #expect(s.append(Data(bytes[cut...])) == ["perché"])
    }
}

@Suite struct RuntimeResolverTests {
    private func defaults() -> UserDefaults {
        let name = "DeckProcessTests.\(UUID().uuidString)"
        return UserDefaults(suiteName: name)!
    }

    @Test func parsesEnvAfterMarkerIgnoringShellNoise() {
        let data = Data("motd noise\n__M__A=1\0PATH=/x:/y\0MULTI=a\nb\0".utf8)
        let env = RuntimeResolver.parseEnv(data, after: "__M__")
        #expect(env == ["A": "1", "PATH": "/x:/y", "MULTI": "a\nb"])
        #expect(RuntimeResolver.parseEnv(Data("no marker".utf8), after: "__M__") == nil)
    }

    @Test func searchUsesDirectoryOrder() {
        #expect(RuntimeResolver.search("sh", in: ["/nope", "/bin", "/usr/bin"]) == "/bin/sh")
        #expect(RuntimeResolver.search("definitely-not-a-tool", in: ["/bin"]) == nil)
    }

    @Test func overrideWinsAndCanBeRemoved() async {
        let resolver = RuntimeResolver(defaults: defaults(), shell: "/bin/sh")
        await resolver.setOverride("/custom/php", for: "php")
        #expect(await resolver.resolve("php") == "/custom/php")
        await resolver.setOverride(nil, for: "php")
        #expect(await resolver.overrides().isEmpty)
    }

    @Test func readsLoginShellEnvironmentAndResolvesTools() async {
        let resolver = RuntimeResolver(defaults: defaults())
        let env = await resolver.loginShellEnvironment()
        #expect(env["PATH"]?.isEmpty == false)
        #expect(await resolver.resolve("sh") != nil)
    }
}
