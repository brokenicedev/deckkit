import DeckLocalization
import SwiftUI

/// Settings → Appearance: pick the app-wide theme, or follow the OS (Snowflake / Snowflake Light).
/// Ported from LaraDeck's `AppearanceSettingsView`.
public struct ThemeSettingsView: View {
    public init() {}

    public var body: some View {
        @Bindable var store = DeckThemeStore.shared

        Form {
            Section {
                Toggle(tr("Sync with OS"), isOn: $store.syncWithSystem)
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 4), spacing: 10) {
                    ForEach(DeckTheme.all) { theme in
                        ThemeCard(theme: theme, selected: store.theme.name == theme.name)
                            .onTapGesture { store.select(theme) }
                            .accessibilityAddTraits(.isButton)
                            .accessibilityLabel(theme.name)
                    }
                }
                .opacity(store.syncWithSystem ? 0.5 : 1)
                Toggle(tr("Animated background"), isOn: $store.animatedBackground)
            } header: {
                Text(tr("Theme"))
            } footer: {
                Text(tr("“Sync with OS” uses Snowflake Light in light mode and Snowflake in dark mode. Picking a theme turns it off."))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }
}

/// Small preview drawn from the theme's own colors (status colors on the rows).
private struct ThemeCard: View {
    let theme: DeckTheme
    let selected: Bool

    var body: some View {
        VStack(spacing: 4) {
            ZStack(alignment: .topLeading) {
                if theme.glass {
                    LinearGradient(colors: theme.blobs, startPoint: .topLeading, endPoint: .bottomTrailing)
                } else {
                    LinearGradient(colors: [theme.windowStart, theme.windowEnd], startPoint: .top, endPoint: .bottom)
                }
                VStack(alignment: .leading, spacing: 3) {
                    theme.header.frame(height: 8)
                    ForEach(0..<3) { i in
                        HStack(spacing: 3) {
                            [Color.green, .red, .orange][i].frame(width: 2)
                            RoundedRectangle(cornerRadius: 1)
                                .fill(i == 1 ? theme.accent : theme.text.opacity(0.7))
                                .frame(width: CGFloat(28 + i * 8), height: 3)
                        }
                        .frame(height: 8)
                        .padding(.horizontal, 4)
                    }
                }
            }
            .frame(height: 54)
            .clipShape(RoundedRectangle(cornerRadius: DeckMetrics.chipRadius))
            .overlay(
                RoundedRectangle(cornerRadius: DeckMetrics.chipRadius)
                    .stroke(selected ? theme.accent : Color.secondary.opacity(0.3), lineWidth: selected ? 2 : 1)
            )
            Text(theme.name).font(.caption)
        }
        .contentShape(Rectangle())
    }
}
