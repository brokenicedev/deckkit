import DeckLocalization
import SwiftUI

/// Filter as a capsule chip that opens a menu. Shows the current value; tinted with the accent
/// when it differs from the default, so active filters stand out (Snowflake glass style).
public struct FilterMenu<Value: Hashable>: View {
    public let title: String
    public let systemImage: String
    @Binding public var selection: Value
    public let options: [(value: Value, label: String)]
    public let defaultValue: Value

    public init(_ title: String, systemImage: String, selection: Binding<Value>,
                options: [(value: Value, label: String)], defaultValue: Value) {
        self.title = title
        self.systemImage = systemImage
        _selection = selection
        self.options = options
        self.defaultValue = defaultValue
    }

    private var isActive: Bool { selection != defaultValue }
    private var currentLabel: String { options.first { $0.value == selection }?.label ?? title }

    public var body: some View {
        Menu {
            Picker(title, selection: $selection) {
                ForEach(options.indices, id: \.self) { i in
                    Text(options[i].label).tag(options[i].value)
                }
            }
            .pickerStyle(.inline)
            .labelsHidden()
            if isActive {
                Divider()
                Button(tr("Reset")) { selection = defaultValue }
            }
        } label: {
            HStack(spacing: 5) {
                Image(systemName: systemImage)
                    .font(.system(size: 11, weight: .semibold))
                Text(isActive ? currentLabel : title)
                    .font(.callout.weight(isActive ? .semibold : .regular))
                    .lineLimit(1)
            }
            .foregroundStyle(isActive ? DeckStyle.accent : Color.primary)
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.visible)
        .fixedSize()
        // The capsule goes around the Menu itself: macOS drops backgrounds set on a menu's label.
        .padding(.leading, 10)
        .padding(.trailing, 6)
        .padding(.vertical, 4)
        .background(isActive ? DeckStyle.accent.opacity(0.14) : DeckStyle.cardBackground, in: Capsule())
        .overlay(Capsule().strokeBorder(isActive ? DeckStyle.accent.opacity(0.45) : DeckStyle.cardBorder, lineWidth: 1))
        .contentShape(Capsule())
        .accessibilityLabel("\(title): \(currentLabel)")
    }
}

/// Small colored counter: "✓ 12".
public struct CountPill: View {
    public let count: Int
    public let label: String
    public let systemImage: String
    public let color: Color

    public init(_ count: Int, _ label: String, systemImage: String, color: Color) {
        self.count = count
        self.label = label
        self.systemImage = systemImage
        self.color = color
    }

    public var body: some View {
        HStack(spacing: 4) {
            Image(systemName: systemImage).font(.system(size: 10, weight: .bold))
            Text("\(count)").font(.callout.weight(.semibold).monospacedDigit())
        }
        .foregroundStyle(color)
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
        .background(color.opacity(0.14), in: Capsule())
        .help("\(count) \(label)")
        .accessibilityLabel("\(count) \(label)")
    }
}
