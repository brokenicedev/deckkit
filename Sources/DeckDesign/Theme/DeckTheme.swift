import SwiftUI

/// App-wide color theme of the Deck suite. Ported from LaraDeck's `AppTheme`
/// (laradeck/UI/Theme/AppTheme.swift) with the same seven themes and values.
/// LaraDeck-only colors (dump viewer) are not included.
public struct DeckTheme: Equatable, Identifiable, Sendable {
    public var name: String
    public var isDark: Bool
    public var monospace = false
    /// Snowflake style: translucent window with drifting gradient blobs and frosted-glass cards.
    public var glass = false
    /// Blob colors for glass themes (three stops).
    public var blobs: [Color] = []

    public var windowStart: Color
    public var windowEnd: Color
    public var header: Color
    public var text: Color
    public var secondaryText: Color
    public var accent: Color
    public var hover: Color
    public var border: Color
    public var codeBackground: Color
    public var filename: Color
    public var time: Color
    public var separator: Color
    public var snippetBackground: Color
    public var snippetActiveLine: Color

    /// Opaque console colors (output panel, terminal views).
    public var consoleBackground: Color
    public var consoleForeground: Color

    public var id: String { name }
    public var colorScheme: ColorScheme { isDark ? .dark : .light }

    /// Cards and grouped sections: a faint lift over the window on dark themes, white on light ones.
    /// Glass themes use translucent frosted cards over the gradient.
    public var cardBackground: Color {
        if glass { return isDark ? Color.white.opacity(0.07) : Color.white.opacity(0.6) }
        return isDark ? Color.white.opacity(0.045) : Color.white
    }

    /// Light themes get a soft gray page so white cards stand out; glass themes stay clear.
    public var pageBackground: Color {
        if glass { return .clear }
        return isDark ? windowStart : Color(white: 0.965)
    }

    /// Soft drop shadow under glass cards; flat themes have none.
    public var cardShadow: Color { glass ? Color.black.opacity(isDark ? 0.35 : 0.10) : .clear }

    public static let all: [DeckTheme] = [
        .copyDeck, .copyDeckLight, .snowflake, .snowflakeLight, .midnight, .daylight, .hackerman, .artisan, .vishal,
    ]

    /// Families that switch dark/light when “Sync with OS” is on (same preset, not Snowflake-only).
    public var syncFamily: String {
        switch name {
        case "Snowflake Light": return "Snowflake"
        case "CopyDeck Light": return "CopyDeck"
        case "Daylight": return "Midnight"
        default: return name
        }
    }

    public static func named(_ name: String) -> DeckTheme {
        all.first { $0.name.lowercased() == name.lowercased() } ?? .snowflake
    }

    /// Picks the dark or light variant for a family key when syncing with macOS appearance.
    public static func synced(family: String, systemIsDark: Bool) -> DeckTheme {
        switch family {
        case "CopyDeck":
            return systemIsDark ? .copyDeck : .copyDeckLight
        case "Snowflake":
            return systemIsDark ? .snowflake : .snowflakeLight
        case "Midnight":
            return systemIsDark ? .midnight : .daylight
        default:
            return named(family)
        }
    }

    /// Whether this card represents the active choice (exact theme or family when syncing).
    public func matchesSelection(themeName: String, syncWithSystem: Bool) -> Bool {
        if syncWithSystem, hasSyncPair {
            return syncFamily == Self.named(themeName).syncFamily
        }
        return name.caseInsensitiveCompare(themeName) == .orderedSame
    }

  private var hasSyncPair: Bool {
        switch syncFamily {
        case "CopyDeck", "Snowflake", "Midnight": return true
        default: return false
        }
    }

    private static func make(_ name: String, dark: Bool, mono: Bool = false, blobs: [String]? = nil,
                             console: (String, String), _ c: [String]) -> DeckTheme {
        let col = c.map { Color(hex: $0) }
        var t = DeckTheme(name: name, isDark: dark, monospace: mono,
                          windowStart: col[0], windowEnd: col[1], header: col[2], text: col[3], secondaryText: col[4],
                          accent: col[5], hover: col[6], border: col[7], codeBackground: col[8], filename: col[9],
                          time: col[10], separator: col[11], snippetBackground: col[12], snippetActiveLine: col[13],
                          consoleBackground: Color(hex: console.0), consoleForeground: Color(hex: console.1))
        if let blobs {
            t.glass = true
            t.blobs = blobs.map { Color(hex: $0) }
        }
        return t
    }

    //                                                                windowStart windowEnd  header     text       secondary  accent     hover        border       code         filename   time       separator  snippetBg  snippetActive
    public static let snowflake = make("Snowflake", dark: true, blobs: ["#0b1e3a", "#123a6b", "#0e6e8c"], console: ("#0b1e3a", "#e6eef8"),
                                       ["#0b1e3a", "#123a6b", "#0b1e3a", "#ffffff", "#ffffff9e", "#3ba7ff", "#ffffff12", "#ffffff1a", "#ffffff0d", "#9fb3cc", "#9fb3cc", "#3ba7ff", "#123a6b", "#1d5a9e"])
    public static let snowflakeLight = make("Snowflake Light", dark: false, blobs: ["#ddefff", "#bfe0ff", "#c9f4f2"], console: ("#ffffff", "#111827"),
                                            ["#ddefff", "#bfe0ff", "#ddefff", "#111827", "#1118279e", "#3ba7ff", "#ffffff66", "#0000000f", "#0000000a", "#4b6584", "#4b6584", "#3ba7ff", "#eef6ff", "#cfe6ff"])
    public static let midnight = make("Midnight", dark: true, console: ("#100322", "#e6e0f5"),
                                      ["#14052e", "#1c0840", "#110425", "#ffffff", "#a897d3", "#ff6a00", "#ffffff0d", "#493b6d", "#ffffff0d", "#8e81b1", "#8e81b1", "#ff6a00", "#34245c", "#4c00c7"])
    public static let daylight = make("Daylight", dark: false, console: ("#ffffff", "#1a1a1a"),
                                      ["#ffffff", "#ffffff", "#e6e6e6", "#000000", "#553b97", "#ff6a00", "#f2f2f233", "#a1a1aa4d", "#f2f2f2", "#847a99", "#847a99", "#ff6a00", "#f2f2f2", "#e0d1f5"])
    public static let hackerman = make("Hackerman", dark: true, mono: true, console: ("#000000", "#52ff33"),
                                       ["#000000", "#000000", "#000000", "#52ff33", "#4bac39", "#5ada44", "#061504", "#194610", "#ffffff0d", "#4bac39", "#4bac39", "#52ff33", "#061504", "#194610"])
    public static let artisan = make("Artisan", dark: false, console: ("#ffffff", "#21201c"),
                                     ["#ffffff", "#ffffff", "#e6e6e6", "#21201c", "#82827d", "#f72f02", "#dbdad726", "#e6e6e6", "#f2f2f2", "#82827d", "#82827d", "#f72f02", "#ffffff", "#ffe1db"])
    public static let vishal = make("Vishal", dark: false, console: ("#ffffff", "#05038c"),
                                    ["#ffffff", "#ffffff", "#f2f2f2", "#05038c", "#00000066", "#ff8f1f", "#f2f2f266", "#a1a1aa4d", "#f2f2f2", "#847a99", "#847a99", "#ff6a00", "#f2f2f2", "#e0d1f5"])
    /// Flat dark panel (no glass) — the look CopyDeck used before theme presets from the Deck kit.
    public static let copyDeck = make("CopyDeck", dark: true, console: ("#1c1c1e", "#f5f5f7"),
                                      ["#1c1c1e", "#2c2c2e", "#232325", "#f5f5f7", "#98989d", "#f5a30b", "#ffffff14", "#48484a",
                                       "#ffffff0d", "#aeaeb2", "#636366", "#f5a30b", "#2c2c2e", "#3a3a3c"])
    public static let copyDeckLight = make("CopyDeck Light", dark: false, console: ("#f2f2f7", "#1c1c1e"),
                                           ["#f2f2f7", "#e8e8ed", "#ebebef", "#1c1c1e", "#6e6e73", "#d4880a", "#0000000a", "#c7c7cc",
                                            "#00000008", "#8e8e93", "#aeaeb2", "#d4880a", "#e8e8ed", "#d1d1d6"])
}
