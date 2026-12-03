import AppKit
import DeckLocalization
import SwiftUI

/// Colors of the docked bottom panel, taken from the active theme.
@MainActor
public enum LogPanelStyle {
    private static var theme: DeckTheme { DeckThemeStore.shared.theme }
    /// Glass themes: translucent, so the window gradient shows through like the cards.
    public static var background: Color {
        theme.glass ? (theme.isDark ? Color.black.opacity(0.28) : Color.white.opacity(0.55)) : theme.consoleBackground
    }
    public static var headerBackground: Color {
        theme.glass ? (theme.isDark ? Color.white.opacity(0.05) : Color.white.opacity(0.45)) : theme.header
    }
    public static var foreground: Color { theme.text }
    public static var secondary: Color { theme.secondaryText }
    public static var separator: Color { theme.border }
}

/// Panel docked at the bottom of a page: title, optional accessory (e.g. tab picker), Clear,
/// collapse; drag the top edge to resize. Height and collapsed state persist per `storageKey`.
/// Ported from LaraDeck's `LogPanel`.
public struct LogPanel<Accessory: View, Content: View>: View {
    var title: String
    var onClear: (() -> Void)?
    @ViewBuilder var accessory: () -> Accessory
    @ViewBuilder var content: () -> Content

    @AppStorage private var height: Double
    @AppStorage private var collapsed: Bool
    @State private var dragStartHeight: Double?

    public init(title: String = tr("Logs"), storageKey: String = "logPanel", onClear: (() -> Void)? = nil,
                @ViewBuilder accessory: @escaping () -> Accessory = { EmptyView() },
                @ViewBuilder content: @escaping () -> Content) {
        self.title = title
        self.onClear = onClear
        self.accessory = accessory
        self.content = content
        _height = AppStorage(wrappedValue: 240, "\(storageKey)Height")
        _collapsed = AppStorage(wrappedValue: false, "\(storageKey)Collapsed")
    }

    public var body: some View {
        VStack(spacing: 0) {
            resizeHandle
            header
            if !collapsed {
                LogPanelStyle.separator.frame(height: 1)
                content()
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    .frame(height: height)
            }
        }
        .background(LogPanelStyle.background)
        .background { if DeckStyle.current.glass { VisualEffectBackground(material: .hudWindow, blending: .withinWindow).opacity(0.5) } }
    }

    private var header: some View {
        HStack(spacing: 10) {
            Button {
                withAnimation(.easeInOut(duration: 0.15)) { collapsed.toggle() }
            } label: {
                Image(systemName: collapsed ? "chevron.up" : "chevron.down")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(LogPanelStyle.secondary)
                    .frame(width: 14)
            }
            .buttonStyle(.plain)
            .help(collapsed ? tr("Show {1}", title) : tr("Hide {1}", title))

            Text(title)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(LogPanelStyle.foreground)

            accessory()

            Spacer()

            if let onClear, !collapsed {
                Button(tr("Clear"), action: onClear)
                    .buttonStyle(.plain)
                    .font(.system(size: 12))
                    .foregroundStyle(LogPanelStyle.secondary)
            }
        }
        .padding(.horizontal, DeckMetrics.rowPaddingH)
        .frame(height: 32)
        .background(LogPanelStyle.headerBackground)
    }

    /// Thin strip on the top edge; drag it to change the panel height.
    private var resizeHandle: some View {
        Rectangle()
            .fill(Color.black.opacity(0.35))
            .frame(height: 1)
            .overlay {
                Color.clear
                    .frame(height: 8)
                    .contentShape(Rectangle())
                    .onHover { inside in
                        if inside { NSCursor.resizeUpDown.push() } else { NSCursor.pop() }
                    }
                    .gesture(
                        DragGesture(minimumDistance: 1)
                            .onChanged { value in
                                guard !collapsed else { return }
                                let start = dragStartHeight ?? height
                                dragStartHeight = start
                                height = min(max(start - value.translation.height, 100), 700)
                            }
                            .onEnded { _ in dragStartHeight = nil }
                    )
            }
    }
}

/// Plain-text log in the panel: monospaced, errors red, warnings orange, follows the bottom.
public struct LogTextView: View {
    public let text: String
    public var placeholder: String

    public init(text: String, placeholder: String = tr("No output yet.")) {
        self.text = text
        self.placeholder = placeholder
    }

    public var body: some View {
        ScrollView {
            Text(styled)
                .font(.system(size: 12, design: .monospaced))
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, DeckMetrics.rowPaddingH)
                .padding(.vertical, 10)
        }
        .defaultScrollAnchor(.bottom)
    }

    private var styled: AttributedString {
        guard !text.isEmpty else {
            var empty = AttributedString(placeholder)
            empty.foregroundColor = LogPanelStyle.secondary
            return empty
        }
        var result = AttributedString()
        for (index, line) in text.split(separator: "\n", omittingEmptySubsequences: false).enumerated() {
            var part = AttributedString((index == 0 ? "" : "\n") + line)
            switch LogLineTone(line) {
            case .error: part.foregroundColor = Color(red: 1, green: 0.42, blue: 0.4)
            case .warning: part.foregroundColor = Color(red: 1, green: 0.72, blue: 0.3)
            case .normal: part.foregroundColor = LogPanelStyle.foreground
            }
            result += part
        }
        return result
    }
}

/// Classification of a log line for coloring.
public enum LogLineTone: Equatable, Sendable {
    case normal, warning, error

    public init(_ line: some StringProtocol) {
        let upper = line.uppercased()
        if upper.contains("ERROR") || upper.contains("FATAL") || upper.contains("PANIC") {
            self = .error
        } else if upper.contains("WARN") {
            self = .warning
        } else {
            self = .normal
        }
    }
}
