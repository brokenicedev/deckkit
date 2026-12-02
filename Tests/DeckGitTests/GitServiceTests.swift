import DeckProcess
import Foundation
import Testing
@testable import DeckGit

/// Temporary git repository, removed at deinit.
private final class TempRepo {
    let path: String

    init() async throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("deckgit-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        // realpath, as git reports it (resolvingSymlinksInPath drops the /private prefix).
        path = String(cString: realpath(url.path, nil))
        try await git("init", "-q", "-b", "main")
        try await git("config", "user.email", "test@example.invalid")
        try await git("config", "user.name", "Test")
        try await git("config", "commit.gpgsign", "false")
    }

    deinit { try? FileManager.default.removeItem(atPath: path) }

    func write(_ name: String, _ content: String = "x") throws {
        let url = URL(fileURLWithPath: path).appendingPathComponent(name)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try content.write(to: url, atomically: true, encoding: .utf8)
    }

    @discardableResult
    func git(_ args: String...) async throws -> String {
        let out = try await ProcessRunner.capture(ProcessSpec(executable: "/usr/bin/git", arguments: ["-C", path] + args))
        guard out.result.succeeded else { throw NSError(domain: "git", code: 1, userInfo: [NSLocalizedDescriptionKey: out.stderrText]) }
        return out.stdoutText.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

@Suite struct GitServiceTests {
    let service = GitService()

    @Test func notARepository() async throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("nogit-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        #expect(await service.snapshot(at: dir.path) == nil)
    }

    @Test func emptyRepositoryHasBranchButNoSHA() async throws {
        let repo = try await TempRepo()
        let snap = try #require(await service.snapshot(at: repo.path))
        #expect(snap.branch == "main")
        #expect(snap.sha == nil)
        #expect(!snap.isDirty)
    }

    @Test func cleanCommitThenLocalChanges() async throws {
        let repo = try await TempRepo()
        try repo.write("a.txt")
        try repo.write("b.txt")
        try await repo.git("add", ".")
        try await repo.git("commit", "-q", "-m", "init")
        let head = try await repo.git("rev-parse", "HEAD")

        var snap = try #require(await service.snapshot(at: repo.path))
        #expect(snap.sha == head)
        #expect(snap.shortSHA == String(head.prefix(7)))
        #expect(!snap.isDirty)

        try repo.write("a.txt", "changed")
        try repo.write("new file.txt")
        try await repo.git("mv", "b.txt", "c.txt")
        snap = try #require(await service.snapshot(at: repo.path))
        let byPath = Dictionary(uniqueKeysWithValues: snap.changes.map { ($0.path, $0) })
        #expect(byPath["a.txt"]?.kind == .modified)
        #expect(byPath["a.txt"]?.staged == false)
        #expect(byPath["new file.txt"]?.kind == .untracked)
        #expect(byPath["c.txt"]?.kind == .renamed)
        #expect(byPath["c.txt"]?.originalPath == "b.txt")
        #expect(byPath["c.txt"]?.staged == true)
    }

    @Test func subfolderResolvesRootAndDetachedHeadShowsShortSHA() async throws {
        let repo = try await TempRepo()
        try repo.write("app/x.php")
        try await repo.git("add", ".")
        try await repo.git("commit", "-q", "-m", "init")
        let head = try await repo.git("rev-parse", "HEAD")
        try await repo.git("checkout", "-q", "--detach")

        let snap = try #require(await service.snapshot(at: repo.path + "/app"))
        #expect(snap.root == repo.path)
        #expect(snap.branch == nil)
        #expect(snap.displayRef == String(head.prefix(7)))
    }

    @Test func currentRefShowsBranchOrShortSHA() async throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("nogit-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        #expect(await service.currentRef(at: dir.path) == nil)

        let repo = try await TempRepo()
        #expect(await service.currentRef(at: repo.path) == "main")

        try repo.write("app/x.php")
        try await repo.git("add", ".")
        try await repo.git("commit", "-q", "-m", "init")
        #expect(await service.currentRef(at: repo.path + "/app") == "main")

        let short = try await repo.git("rev-parse", "--short", "HEAD")
        try await repo.git("checkout", "-q", "--detach")
        #expect(await service.currentRef(at: repo.path) == short)
    }

    @Test func parsesPorcelainEdgeCases() {
        let text = " M a.txt\0MM b.txt\0R  new.txt\0old.txt\0?? dir/z\0UU conflict.txt\0 D gone.txt\0"
        let changes = GitService.parsePorcelain(text)
        #expect(changes.map(\.path) == ["a.txt", "b.txt", "new.txt", "dir/z", "conflict.txt", "gone.txt"])
        #expect(changes.map(\.kind) == [.modified, .modified, .renamed, .untracked, .conflicted, .deleted])
        #expect(changes[2].originalPath == "old.txt")
        #expect(changes.map(\.staged) == [false, true, true, false, true, false])
    }
}
