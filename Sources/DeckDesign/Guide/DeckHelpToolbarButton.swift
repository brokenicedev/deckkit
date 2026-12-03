import DeckLocalization
import SwiftUI

/// Header “?” control: same tooltip and shortcut hint across the suite.
public struct DeckHelpToolbarButton: View {
  private let action: () -> Void

  public init(action: @escaping () -> Void) {
    self.action = action
  }

  public var body: some View {
    Button(action: action) {
      Image(systemName: "questionmark")
        .font(.system(size: 12, weight: .semibold))
        .frame(width: DeckMetrics.iconButtonSize, height: DeckMetrics.iconButtonSize)
        .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .help(tr("Help for this section (⌘?)"))
  }
}