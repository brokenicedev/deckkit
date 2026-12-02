import SwiftUI

/// Shared surfaces, read from the active `DeckTheme` (Settings → Appearance).
/// Reading them inside a view body registers an Observation dependency, so views re-render
/// when the theme changes. Ported from LaraDeck's `LaradeckTheme`.
@MainActor
public enum DeckStyle {
    public static var current: DeckTheme { DeckThemeStore.shared.theme }

    /// Content area behind sections.
    public static var pageBackground: Color { current.pageBackground }
    /// Grouped section fill.
    public static var cardBackground: Color { current.cardBackground }
    public static var cardBorder: Color { current.border }
    public static var accent: Color { current.accent }

    /// Glass (Snowflake) themes use rounder cards.
    public static var cardCornerRadius: CGFloat { current.glass ? 14 : 10 }
}

/// Spacing and radius tokens. The sibling apps use these values as inline literals;
/// here they are named so every TestDeck view uses the same scale.
public enum DeckMetrics {
    public static let spacingXS: CGFloat = 4
    public static let spacingS: CGFloat = 8
    public static let spacingM: CGFloat = 12
    public static let spacingL: CGFloat = 16
    public static let spacingXL: CGFloat = 24

    /// Padding of a row inside a card (`.detailRow()`).
    public static let rowPaddingH: CGFloat = 14
    public static let rowPaddingV: CGFloat = 9

    /// Padding of a detail page's content.
    public static let pagePadding: CGFloat = 24

    public static let controlRadius: CGFloat = 8
    public static let chipRadius: CGFloat = 6
    public static let iconButtonSize: CGFloat = 28
}

extension View {
    /// White (or dark-elevated) card on the page background; frosted glass with a soft
    /// shadow on Snowflake themes.
    @MainActor
    public func deckCard(cornerRadius: CGFloat? = nil, tint: Color? = nil) -> some View {
        let radius = cornerRadius ?? DeckStyle.cardCornerRadius
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        return background(DeckStyle.cardBackground, in: shape)
            .background { if let tint { shape.fill(tint.opacity(0.10)) } }
            .overlay { shape.strokeBorder(tint?.opacity(0.55) ?? DeckStyle.cardBorder, lineWidth: 1) }
            .shadow(color: DeckStyle.current.cardShadow, radius: 12, y: 6)
    }
}

/// Native macOS bordered button (system bezel, focus ring, accessibility), with an optional
/// colored label (e.g. Run green / Stop red) and a compact size for rows.
public struct DeckOutlineButtonStyle: PrimitiveButtonStyle {
    public var accent: Color?
    public var compact: Bool

    public init(accent: Color? = nil, compact: Bool = false) {
        self.accent = accent
        self.compact = compact
    }

    public func makeBody(configuration: Configuration) -> some View {
        OutlineBody(configuration: configuration, accent: accent, compact: compact)
    }

    /// Colored only while enabled: a tinted disabled button reads as an error state.
    private struct OutlineBody: View {
        let configuration: PrimitiveButtonStyleConfiguration
        let accent: Color?
        let compact: Bool
        @Environment(\.isEnabled) private var isEnabled

        var body: some View {
            Button(configuration)
                .buttonStyle(.bordered)
                .controlSize(compact ? .small : .regular)
                .foregroundStyle(isEnabled ? (accent ?? .primary) : Color.secondary)
        }
    }
}

extension PrimitiveButtonStyle where Self == DeckOutlineButtonStyle {
    public static var deckOutline: DeckOutlineButtonStyle { DeckOutlineButtonStyle() }

    public static func deckOutline(accent: Color? = nil, compact: Bool = false) -> DeckOutlineButtonStyle {
        DeckOutlineButtonStyle(accent: accent, compact: compact)
    }
}

/// Outline-only icon control (play / stop / logs) without filled chrome.
public struct DeckIconButtonStyle: ButtonStyle {
    public var accent: Color

    public init(accent: Color = .secondary) {
        self.accent = accent
    }

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 14, weight: .regular))
            .foregroundStyle(accent.opacity(configuration.isPressed ? 0.55 : 1))
            .frame(minWidth: DeckMetrics.iconButtonSize, minHeight: DeckMetrics.iconButtonSize)
            .contentShape(Rectangle())
    }
}

extension ButtonStyle where Self == DeckIconButtonStyle {
    public static func deckIcon(accent: Color = .secondary) -> DeckIconButtonStyle {
        DeckIconButtonStyle(accent: accent)
    }
}
