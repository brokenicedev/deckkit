import SwiftUI

/// Gallery of every DeckDesign component, for visual review in Xcode previews
/// (light and dark). Public so an app can show it in a debug window.
public struct DeckDesignGallery: View {
    @State private var filter = ""
    @State private var suite = ""
    @State private var status = "failed"

    public init() {}

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DeckMetrics.spacingXL) {
                HStack(spacing: DeckMetrics.spacingS) {
                    Text("DeckDesign").font(.largeTitle.bold())
                    HeaderBadge("Laravel 12", systemImage: "shippingbox")
                    GitBranchBadge(branch: "main", dirty: true)
                }

                HStack(spacing: DeckMetrics.spacingM) {
                    StatTile(systemImage: "checkmark.circle.fill", tint: .green, value: "412", total: "/ 430", label: "Passed", caption: "Last full run")
                    StatTile(systemImage: "xmark.circle.fill", tint: .red, value: "6", label: "Failed", isSelected: true)
                    StatTile(systemImage: "chart.bar.fill", tint: .blue, value: "—", label: "Coverage", caption: "Not available")
                }

                SectionCard("Test statuses") {
                    ForEach(RunStatus.allCases, id: \.self) { status in
                        HStack {
                            RunStatusIcon(status)
                            Text(status.label)
                            Spacer()
                            StatusDot(color: status.color, pulsing: status.isActive)
                        }
                        .detailRow()
                    }
                }

                DetailSection("Environment", footer: "Footnote under the card.") {
                    FilterField("Filter", text: $filter, maxWidth: 180)
                } content: {
                    Text("PHP 8.3 · Homebrew").detailRow()
                    Text("Docker Compose · service laravel.test").detailRow()
                }

                VStack(spacing: DeckMetrics.spacingS) {
                    NoticeBanner(tone: .warning, message: "DB_DATABASE in .env.testing matches .env.")
                    NoticeBanner(tone: .error, message: "vendor/bin/pest not found.")
                    NoticeBanner(tone: .info, message: "PCOV is not installed: coverage unavailable.")
                    NoticeBanner(tone: .success, message: "Environment validated.", onDismiss: {})
                }

                HStack(spacing: DeckMetrics.spacingS) {
                    FilterMenu("Suite", systemImage: "square.stack.3d.up", selection: $suite,
                               options: [("", "All suites"), ("Unit", "Unit"), ("Feature", "Feature")], defaultValue: "")
                    FilterMenu("Status", systemImage: "line.3.horizontal.decrease", selection: $status,
                               options: [("all", "All"), ("failed", "Failed")], defaultValue: "all")
                    CountPill(412, "passed", systemImage: "checkmark", color: .green)
                    CountPill(6, "failed", systemImage: "xmark", color: .red)
                }

                HStack {
                    Button("Run") {}.buttonStyle(.deckOutline(accent: .green))
                    Button("Stop") {}.buttonStyle(.deckOutline(accent: .red))
                    Button("Compact") {}.buttonStyle(.deckOutline(compact: true))
                    Button { } label: { Image(systemName: "play.fill") }.buttonStyle(.deckIcon(accent: .green))
                }
            }
            .padding(DeckMetrics.pagePadding)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            LogPanel(title: "Console", storageKey: "galleryPanel", onClear: {}) {
                LogTextView(text: "Running tests…\nWARN deprecated option\nERROR Tests\\Feature\\UserTest failed\nDone.")
            }
        }
        .background { ThemeBackground() }
    }
}

#Preview("Gallery – dark") {
    DeckDesignGallery()
        .frame(width: 900, height: 900)
        .preferredColorScheme(.dark)
}

#Preview("Gallery – light") {
    DeckDesignGallery()
        .frame(width: 900, height: 900)
        .preferredColorScheme(.light)
}

#Preview("Theme settings") {
    Form {
        Section { ThemeSettingsView() }
    }
    .formStyle(.grouped)
    .frame(width: 600, height: 400)
}
