import AppKit
import Observation
import SwiftUI

/// Selected theme, persisted in UserDefaults. Ported from LaraDeck's `ThemeStore`.
/// Views read `DeckThemeStore.shared.theme` (directly or via `DeckStyle`), so Observation
/// re-renders them when it changes.
@MainActor
@Observable
public final class DeckThemeStore {
    public static let shared = DeckThemeStore()

    public var themeName: String { didSet { defaults.set(themeName, forKey: Keys.theme) } }
    public var syncWithSystem: Bool { didSet { defaults.set(syncWithSystem, forKey: Keys.sync) } }
    public var animatedBackground: Bool { didSet { defaults.set(animatedBackground, forKey: Keys.animated) } }
    public private(set) var systemIsDark: Bool

    /// When syncing, keeps the selected family and only follows macOS light/dark (not always Snowflake).
    public var theme: DeckTheme {
        if syncWithSystem { return DeckTheme.synced(family: themeFamilyKey, systemIsDark: systemIsDark) }
        return DeckTheme.named(themeName)
    }

    /// Family key persisted when the user picks a theme card (CopyDeck, Snowflake, …).
    public var themeFamilyKey: String {
        DeckTheme.named(themeName).syncFamily
    }

    private let defaults: UserDefaults
    private enum Keys {
        static let theme = "appTheme"
        static let sync = "appThemeSyncWithSystem"
        static let animated = "appThemeAnimatedBackground"
    }

    /// `defaults` is injectable for tests; the app uses `shared`.
    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        themeName = defaults.string(forKey: Keys.theme) ?? DeckTheme.snowflake.name
        syncWithSystem = defaults.object(forKey: Keys.sync) as? Bool ?? true
        animatedBackground = defaults.object(forKey: Keys.animated) as? Bool ?? true
        systemIsDark = Self.readSystemIsDark()

        // The app's own appearance is forced by the theme, so read the global OS setting instead.
        DistributedNotificationCenter.default().addObserver(
            forName: .init("AppleInterfaceThemeChangedNotification"), object: nil, queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.systemIsDark = Self.readSystemIsDark() }
        }
    }

    public func select(_ theme: DeckTheme) {
        themeName = syncWithSystem ? theme.syncFamily : theme.name
    }

    public func isThemeSelected(_ theme: DeckTheme) -> Bool {
        theme.matchesSelection(themeName: themeName, syncWithSystem: syncWithSystem)
    }

    private nonisolated static func readSystemIsDark() -> Bool {
        UserDefaults.standard.string(forKey: "AppleInterfaceStyle") == "Dark"
    }
}

extension View {
    /// Applies the active theme to a scene's root: color scheme, title bar, monospaced font
    /// for mono themes. Controls keep the system look on every theme.
    @MainActor
    public func appThemed() -> some View {
        modifier(AppThemeModifier())
    }

    /// Title bar / toolbar in the theme's header color instead of the system gray.
    /// Glass themes hide the toolbar background so the gradient shows through.
    /// Apply per split-view column too, since the toolbar background resolves per column.
    @MainActor
    @ViewBuilder
    public func themedToolbar() -> some View {
        let theme = DeckThemeStore.shared.theme
        if theme.glass {
            toolbarBackground(.hidden, for: .windowToolbar)
        } else {
            toolbarBackground(theme.header, for: .windowToolbar)
                .toolbarBackground(.visible, for: .windowToolbar)
        }
    }
}

private struct AppThemeModifier: ViewModifier {
    func body(content: Content) -> some View {
        let theme = DeckThemeStore.shared.theme
        content
            .preferredColorScheme(theme.colorScheme)
            .fontDesign(theme.monospace ? .monospaced : .default)
            .themedToolbar()
    }
}
