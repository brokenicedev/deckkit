import Foundation

/// Resolves absolute paths for developer tools (php, composer, node, docker, git, …) and the
/// environment of the user's login shell. Ported from LaraDeck's `RuntimeResolver`.
///
/// GUI apps don't inherit the PATH built by the login shell (Homebrew, Herd, asdf, mise, nvm,
/// fnm, Volta), so the login-shell environment is read once and cached.
///
/// Differences from LaraDeck:
/// - it is an `actor` instead of a lock-based singleton, and overrides live in an injectable
///   `UserDefaults`;
/// - the login shell's PATH is searched **before** the fixed folders, so the tool a user gets in
///   Terminal (e.g. Herd's php) wins over Homebrew's;
/// - the shell is the user's (`$SHELL`), read with `env -0` after a marker so rc-file noise and
///   values with newlines cannot corrupt the result, and it has a timeout.
public actor RuntimeResolver {
    public static let shared = RuntimeResolver()

    public static let knownTools = ["php", "composer", "node", "npm", "pnpm", "yarn", "bun", "docker", "git"]

    static let fallbackSearchPaths = ["/opt/homebrew/bin", "/opt/homebrew/sbin", "/usr/local/bin", "/usr/local/sbin", "/usr/bin", "/bin"]

    private let defaults: UserDefaults
    private let overridesKey = "runtimePathOverrides"
    private let shell: String
    private var cache: [String: String] = [:]
    private var loginEnvironment: [String: String]?

    public init(defaults: UserDefaults = .standard, shell: String? = nil) {
        self.defaults = defaults
        self.shell = shell ?? ProcessInfo.processInfo.environment["SHELL"].flatMap { $0.hasPrefix("/") ? $0 : nil } ?? "/bin/zsh"
    }

    // MARK: Overrides (Settings)

    public func overrides() -> [String: String] {
        defaults.dictionary(forKey: overridesKey) as? [String: String] ?? [:]
    }

    /// Manual path from Settings; takes priority over detection. `nil` or empty removes it.
    public func setOverride(_ path: String?, for tool: String) {
        var all = overrides()
        if let path, !path.isEmpty { all[tool] = path } else { all.removeValue(forKey: tool) }
        defaults.set(all, forKey: overridesKey)
        cache.removeValue(forKey: tool)
    }

    // MARK: Resolution

    /// Absolute path of `tool`, or nil when it cannot be found.
    public func resolve(_ tool: String) async -> String? {
        if let override = overrides()[tool] { return override }
        if let cached = cache[tool] { return cached }
        let path = (await loginShellEnvironment())["PATH"] ?? ""
        let found = Self.search(tool, in: path.split(separator: ":").map(String.init) + Self.fallbackSearchPaths)
        if let found { cache[tool] = found }
        return found
    }

    /// Clears cached paths and environment (e.g. after the user installs a tool).
    public func invalidate() {
        cache.removeAll()
        loginEnvironment = nil
    }

    static func search(_ tool: String, in directories: [String]) -> String? {
        if tool.hasPrefix("/") { return FileManager.default.isExecutableFile(atPath: tool) ? tool : nil }
        for dir in directories where !dir.isEmpty {
            let candidate = (dir as NSString).appendingPathComponent(tool)
            if FileManager.default.isExecutableFile(atPath: candidate) { return candidate }
        }
        return nil
    }

    // MARK: Login shell environment

    /// The environment a login shell ends up with, cached after the first call. Spawned tools
    /// need it because they shell out to other binaries through PATH themselves.
    /// Falls back to the app's own environment if the shell fails.
    public func loginShellEnvironment() async -> [String: String] {
        if let loginEnvironment { return loginEnvironment }
        let marker = "__DECK_ENV_BEGIN__"
        let spec = ProcessSpec(executable: shell, arguments: ["-ilc", "printf '\(marker)'; /usr/bin/env -0"],
                               timeout: .seconds(10), terminationGrace: .seconds(1))
        var result = ProcessInfo.processInfo.environment
        if let output = try? await ProcessRunner.capture(spec), output.result.termination == .exited,
           let parsed = Self.parseEnv(output.stdout, after: marker), parsed["PATH"] != nil {
            result = parsed
        }
        loginEnvironment = result
        return result
    }

    static func parseEnv(_ data: Data, after marker: String) -> [String: String]? {
        guard let range = data.range(of: Data(marker.utf8)) else { return nil }
        var env: [String: String] = [:]
        for entry in data[range.upperBound...].split(separator: 0) {
            let s = String(decoding: entry, as: UTF8.self)
            guard let eq = s.firstIndex(of: "="), eq != s.startIndex else { continue }
            env[String(s[..<eq])] = String(s[s.index(after: eq)...])
        }
        return env
    }
}
