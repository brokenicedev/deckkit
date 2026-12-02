import Foundation

/// Everything needed to launch a process. Arguments are passed as an array, never through a
/// shell, so values coming from the project or the user cannot inject commands.
public struct ProcessSpec: Sendable, Hashable {
    /// Absolute path of the executable. Resolve tool names with `RuntimeResolver` first.
    public var executable: String
    public var arguments: [String]
    /// Full environment of the child. `nil` inherits the app's environment.
    public var environment: [String: String]?
    public var workingDirectory: String?
    /// Wall-clock limit; when exceeded the whole process group is terminated.
    public var timeout: Duration?
    /// Time between SIGTERM and SIGKILL when terminating.
    public var terminationGrace: Duration

    public init(executable: String, arguments: [String] = [], environment: [String: String]? = nil,
                workingDirectory: String? = nil, timeout: Duration? = nil, terminationGrace: Duration = .seconds(3)) {
        self.executable = executable
        self.arguments = arguments
        self.environment = environment
        self.workingDirectory = workingDirectory
        self.timeout = timeout
        self.terminationGrace = terminationGrace
    }

    /// The command as a single copyable line for display ("Copy command"), with POSIX
    /// shell quoting. Display only: execution never goes through a shell.
    public var commandLine: String {
        ([executable] + arguments).map(ShellQuoting.quote).joined(separator: " ")
    }
}

public enum ShellQuoting {
    /// Quotes a word for a POSIX shell only when needed.
    public static func quote(_ word: String) -> String {
        if word.isEmpty { return "''" }
        let safe = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "@%+=:,./-_"))
        if word.unicodeScalars.allSatisfy(safe.contains) { return word }
        return "'" + word.replacingOccurrences(of: "'", with: #"'\''"#) + "'"
    }
}

/// Events emitted by a running process, in order. `.exited` is always the last one.
public enum ProcessEvent: Sendable, Equatable {
    case started(pid: Int32)
    case stdout(Data)
    case stderr(Data)
    case exited(ProcessResult)
}

public struct ProcessResult: Sendable, Equatable {
    public enum Termination: Sendable, Equatable {
        /// The process ended on its own (any exit code).
        case exited
        /// Stopped through `ProcessHandle.terminate()` or because the consumer went away.
        case cancelled
        /// Stopped because `ProcessSpec.timeout` elapsed.
        case timedOut
    }

    /// Exit status, or `nil` when the process was killed by a signal.
    public var exitCode: Int32?
    /// Signal that killed the process, if any.
    public var signal: Int32?
    public var termination: Termination
    public var duration: Duration

    public var succeeded: Bool { termination == .exited && exitCode == 0 }
}

public enum ProcessError: Error, Equatable, LocalizedError {
    case executableNotAbsolute(String)
    case executableNotFound(String)
    case workingDirectoryNotFound(String)
    case spawnFailed(path: String, errno: Int32)

    public var errorDescription: String? {
        switch self {
        case .executableNotAbsolute(let p): "Executable must be an absolute path: \(p)"
        case .executableNotFound(let p): "Executable not found or not executable: \(p)"
        case .workingDirectoryNotFound(let p): "Working directory not found: \(p)"
        case .spawnFailed(let p, let e): "Could not start \(p): \(String(cString: strerror(e)))"
        }
    }
}
