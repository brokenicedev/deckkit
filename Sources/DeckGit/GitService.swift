import DeckProcess
import Foundation

/// State of a repository at a point in time, attached to every test run.
public struct GitSnapshot: Sendable, Equatable, Codable {
    /// Repository root (may be a parent of the project folder).
    public var root: String
    /// Current branch, nil when HEAD is detached.
    public var branch: String?
    /// Full SHA of HEAD, nil in a repository without commits.
    public var sha: String?
    public var changes: [GitFileChange]

    public var isDirty: Bool { !changes.isEmpty }
    public var shortSHA: String? { sha.map { String($0.prefix(7)) } }
    /// Branch name, or short SHA when detached (as LaraDeck shows it).
    public var displayRef: String? { branch ?? shortSHA }
}

public struct GitFileChange: Sendable, Equatable, Codable, Hashable {
    public enum Kind: String, Sendable, Codable {
        case modified, added, deleted, renamed, copied, untracked, conflicted, typeChanged, other
    }

    /// Path relative to the repository root.
    public var path: String
    /// Previous path for renames and copies.
    public var originalPath: String?
    public var kind: Kind
    public var staged: Bool
}

/// Reads git metadata. Read-only: never changes the repository.
/// Extends LaraDeck's `GitRepositoryService` (branch only) with SHA and local changes.
public struct GitService: Sendable {
    public var gitPath: String

    public init(gitPath: String = "/usr/bin/git") {
        self.gitPath = gitPath
    }

    /// Uses the git found in the login shell PATH, falling back to /usr/bin/git.
    public static func resolved(using resolver: RuntimeResolver = .shared) async -> GitService {
        GitService(gitPath: await resolver.resolve("git") ?? "/usr/bin/git")
    }

    /// Snapshot of the repository containing `path`, or nil if it is not inside a work tree.
    public func snapshot(at path: String) async -> GitSnapshot? {
        guard let root = await run(["rev-parse", "--show-toplevel"], in: path)?.trimmed, !root.isEmpty else { return nil }
        async let sha = run(["rev-parse", "--verify", "--quiet", "HEAD"], in: root)
        async let branch = run(["symbolic-ref", "--quiet", "--short", "HEAD"], in: root)
        async let status = run(["status", "--porcelain=v1", "-z", "--untracked-files=normal"], in: root)
        let changes = (await status).map(Self.parsePorcelain) ?? []
        return GitSnapshot(root: root, branch: (await branch)?.trimmed.nilIfEmpty,
                           sha: (await sha)?.trimmed.nilIfEmpty, changes: changes)
    }

    /// Current branch (or short SHA when detached), nil when `path` is not inside a work tree
    /// or the repository has no commits. Cheaper than `snapshot(at:)`: it doesn't run `git status`.
    public func currentRef(at path: String) async -> String? {
        if let branch = await run(["symbolic-ref", "--quiet", "--short", "HEAD"], in: path)?.trimmed.nilIfEmpty {
            return branch
        }
        return await run(["rev-parse", "--verify", "--quiet", "--short", "HEAD"], in: path)?.trimmed.nilIfEmpty
    }

    private func run(_ arguments: [String], in directory: String) async -> String? {
        var env = ProcessInfo.processInfo.environment
        env["GIT_OPTIONAL_LOCKS"] = "0"   // never take the index lock while the user works
        env["LC_ALL"] = "C"
        env["GIT_TERMINAL_PROMPT"] = "0"
        let spec = ProcessSpec(executable: gitPath, arguments: ["-C", directory] + arguments,
                               environment: env, timeout: .seconds(15))
        guard let output = try? await ProcessRunner.capture(spec), output.result.succeeded else { return nil }
        return output.stdoutText
    }

    /// Parses `git status --porcelain=v1 -z`.
    static func parsePorcelain(_ text: String) -> [GitFileChange] {
        var entries = text.split(separator: "\0", omittingEmptySubsequences: true).map(String.init)[...]
        var changes: [GitFileChange] = []
        while let entry = entries.popFirst() {
            guard entry.count > 3 else { continue }
            let x = entry[entry.startIndex]
            let y = entry[entry.index(after: entry.startIndex)]
            let path = String(entry.dropFirst(3))
            var original: String?
            if x == "R" || x == "C" { original = entries.popFirst() }
            changes.append(GitFileChange(path: path, originalPath: original, kind: kind(x, y),
                                         staged: x != " " && x != "?"))
        }
        return changes
    }

    private static func kind(_ x: Character, _ y: Character) -> GitFileChange.Kind {
        let pair = String([x, y])
        if pair == "??" { return .untracked }
        if ["DD", "AU", "UD", "UA", "DU", "AA", "UU"].contains(pair) { return .conflicted }
        let c = x == " " ? y : x
        switch c {
        case "M": return .modified
        case "A": return .added
        case "D": return .deleted
        case "R": return .renamed
        case "C": return .copied
        case "T": return .typeChanged
        default: return .other
        }
    }
}

private extension String {
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
    var nilIfEmpty: String? { isEmpty ? nil : self }
}
