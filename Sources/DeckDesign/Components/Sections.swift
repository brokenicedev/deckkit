import SwiftUI

/// A titled card used by detail pages: headline + optional trailing control, rows in a card,
/// optional footnote. Rows use `.detailRow()`. Ported from LaraDeck.
public struct DetailSection<Content: View, Accessory: View>: View {
    let title: String
    var footer: String?
    @ViewBuilder var accessory: () -> Accessory
    @ViewBuilder var content: () -> Content

    public init(_ title: String, footer: String? = nil,
                @ViewBuilder accessory: @escaping () -> Accessory = { EmptyView() },
                @ViewBuilder content: @escaping () -> Content) {
        self.title = title
        self.footer = footer
        self.accessory = accessory
        self.content = content
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: DeckMetrics.spacingS) {
            HStack(alignment: .firstTextBaseline) {
                Text(title).font(.headline)
                Spacer()
                accessory()
            }
            VStack(alignment: .leading, spacing: 0) {
                content()
            }
            .clipShape(RoundedRectangle(cornerRadius: DeckStyle.cardCornerRadius, style: .continuous))
            .deckCard()
            if let footer {
                Text(footer)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

extension View {
    /// Row inside a `DetailSection` / `SectionCard`: standard padding and a hairline below.
    public func detailRow() -> some View {
        frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, DeckMetrics.rowPaddingH)
            .padding(.vertical, DeckMetrics.rowPaddingV)
            .overlay(alignment: .bottom) {
                Divider().padding(.leading, DeckMetrics.rowPaddingH)
            }
    }
}

/// Compact section: small uppercase title above a card of rows. Ported from AgentDeck
/// (Views/Components.swift) for dense pages such as dashboards.
public struct SectionCard<Accessory: View, Content: View>: View {
    let title: String
    @ViewBuilder var accessory: Accessory
    @ViewBuilder var content: Content

    public init(_ title: String, @ViewBuilder accessory: () -> Accessory, @ViewBuilder content: () -> Content) {
        self.title = title
        self.accessory = accessory()
        self.content = content()
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(alignment: .lastTextBaseline) {
                SectionTitle(title)
                Spacer()
                accessory
            }
            VStack(alignment: .leading, spacing: 0) {
                content
            }
            .padding(.vertical, 6)
            .frame(maxWidth: .infinity, alignment: .leading)
            .deckCard()
        }
    }
}

extension SectionCard where Accessory == EmptyView {
    public init(_ title: String, @ViewBuilder content: () -> Content) {
        self.init(title, accessory: { EmptyView() }, content: content)
    }
}

/// Small uppercase section title (10.5 semibold, tracking 0.3), as in AgentDeck.
public struct SectionTitle: View {
    let text: String

    public init(_ text: String) {
        self.text = text
    }

    public var body: some View {
        Text(text.uppercased())
            .font(.system(size: 10.5, weight: .semibold))
            .tracking(0.3)
            .foregroundStyle(.secondary)
    }
}

/// KPI tile: icon, big number (optionally "/ total"), label and caption. Ported from AgentDeck.
/// `value` is a string so callers can show "—" for data that is not available (never a fake 0).
public struct StatTile: View {
    public var systemImage: String
    public var tint: Color
    public var value: String
    public var total: String?
    public var label: String
    public var caption: String?
    public var isSelected: Bool

    public init(systemImage: String, tint: Color, value: String, total: String? = nil,
                label: String, caption: String? = nil, isSelected: Bool = false) {
        self.systemImage = systemImage
        self.tint = tint
        self.value = value
        self.total = total
        self.label = label
        self.caption = caption
        self.isSelected = isSelected
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 12) {
                Image(systemName: systemImage)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(tint)
                    .frame(width: 26, height: 26)
                    .background(tint.opacity(0.15), in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                HStack(alignment: .firstTextBaseline, spacing: 2) {
                    Text(value)
                        .font(.system(size: 28, weight: .bold, design: .rounded))
                        .monospacedDigit()
                    if let total {
                        Text(total)
                            .font(.title3.weight(.medium))
                            .foregroundStyle(.secondary)
                    }
                }
            }
            VStack(alignment: .leading, spacing: 1) {
                Text(label)
                    .font(.callout.weight(.semibold))
                if let caption {
                    Text(caption)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            .padding(.leading, 38)
        }
        .padding(DeckMetrics.spacingL)
        .frame(maxWidth: .infinity, alignment: .leading)
        .deckCard(tint: isSelected ? tint : nil)
        .contentShape(RoundedRectangle(cornerRadius: DeckStyle.cardCornerRadius))
        .accessibilityElement(children: .combine)
    }
}
