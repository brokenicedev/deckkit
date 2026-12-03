import Foundation

/// Languages the user can pick in Settings. English is the default.
public enum AppLanguage: String, CaseIterable, Identifiable, Sendable {
    case english = "en"
    case italian = "it"

    public var id: String { rawValue }

    /// Always shown in its own language, so it can be found whatever the current language is.
    public var displayName: String {
        switch self {
        case .english: "English"
        case .italian: "Italiano"
        }
    }

    public var locale: Locale { Locale(identifier: rawValue) }
}

/// In-app localization shared by the Deck suite. The language is chosen inside the app
/// (not from macOS settings), so strings are looked up in code: the English text is the key,
/// other languages are dictionaries.
///
/// DeckKit ships the translations of its own components. Each app registers its dictionary
/// at launch with `register(_:for:)`; app entries win over the kit's for the same key.
public enum Localization {
    private static let lock = NSLock()
    nonisolated(unsafe) private static var currentLanguage: AppLanguage = .english
    nonisolated(unsafe) private static var appTables: [AppLanguage: [String: String]] = [:]

    /// Current language. Set by the app at launch and when the user changes it in Settings.
    public static var language: AppLanguage {
        get { lock.withLock { currentLanguage } }
        set { lock.withLock { currentLanguage = newValue } }
    }

    public static var locale: Locale { language.locale }

    /// Adds an app's translations for `language`. Calling it again merges, later entries win.
    public static func register(_ strings: [String: String], for language: AppLanguage) {
        lock.withLock {
            appTables[language, default: [:]].merge(strings) { _, new in new }
        }
    }

    static func translation(for key: String) -> String {
        lock.withLock {
            switch currentLanguage {
            case .english:
                return key
            case .italian:
                return appTables[.italian]?[key] ?? kitItalianStrings[key] ?? key
            }
        }
    }
}

/// Translates an English string into the current language.
/// Placeholders `{1}`, `{2}`… are replaced by `arguments` in order (translations may reorder them).
public func tr(_ key: String, _ arguments: String...) -> String {
    substitute(Localization.translation(for: key), arguments)
}

/// Same as `tr`, choosing between singular and plural by `count` (which is also passed as `{1}`).
public func trCount(_ count: Int, one: String, other: String, _ arguments: String...) -> String {
    substitute(Localization.translation(for: count == 1 ? one : other), [String(count)] + arguments)
}

private func substitute(_ text: String, _ arguments: [String]) -> String {
    var text = text
    for (index, argument) in arguments.enumerated() {
        text = text.replacingOccurrences(of: "{\(index + 1)}", with: argument)
    }
    return text
}
