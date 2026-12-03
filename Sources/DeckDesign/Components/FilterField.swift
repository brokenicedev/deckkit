import AppKit
import DeckLocalization
import SwiftUI

/// Compact search field for filtering a list in place (magnifying glass + clear button),
/// styled like the system search field. Ported from LaraDeck.
public struct FilterField: View {
    public let prompt: String
    @Binding public var text: String
    public var maxWidth: CGFloat?

    public init(_ prompt: String, text: Binding<String>, maxWidth: CGFloat? = 280) {
        self.prompt = prompt
        _text = text
        self.maxWidth = maxWidth
    }

    public var body: some View {
        HStack(spacing: 5) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary)
                .font(.system(size: 12))
            TextField(prompt, text: $text)
                .textFieldStyle(.plain)
            if !text.isEmpty {
                Button {
                    text = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.tertiary)
                }
                .buttonStyle(.plain)
                .help(tr("Clear"))
            }
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 6)
        .background(fieldFill, in: RoundedRectangle(cornerRadius: DeckMetrics.controlRadius, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: DeckMetrics.controlRadius, style: .continuous)
                .strokeBorder(DeckStyle.current.glass ? DeckStyle.cardBorder : Color(nsColor: .separatorColor))
        }
        .frame(maxWidth: maxWidth)
    }

    /// Glass themes: translucent field like AgentDeck's `fieldFill`; flat themes: system field.
    private var fieldFill: Color {
        let theme = DeckStyle.current
        guard theme.glass else { return Color(nsColor: .controlBackgroundColor) }
        return theme.isDark ? Color.white.opacity(0.08) : Color.white.opacity(0.75)
    }
}

extension String {
    /// Case- and diacritic-insensitive match used by filters; an empty query matches all.
    public func matchesFilter(_ query: String) -> Bool {
        let q = query.trimmingCharacters(in: .whitespaces)
        return q.isEmpty || range(of: q, options: [.caseInsensitive, .diacriticInsensitive]) != nil
    }
}
