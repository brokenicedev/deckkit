import DeckLocalization
import SwiftUI

/// Shared help-guide contract for Deck suite apps: window id, ⌘?, menu title pattern,
/// and sizing. Guide *content* lives in each app.
public enum DeckGuide {
  public static let windowID = "deck.guide"

  public static var keyboardShortcut: KeyboardShortcut {
    KeyboardShortcut("?", modifiers: .command)
  }

  public static let defaultWidth: CGFloat = 980
  public static let defaultHeight: CGFloat = 680
  public static let minimumWidth: CGFloat = 820
  public static let minimumHeight: CGFloat = 560

  /// Menu item and window title pattern: `tr("{1} Help", appName)`.
  public static func menuTitle(appName: String) -> String {
    tr("{1} Help", appName)
  }

  /// Runs `prepare` (e.g. pick contextual topic), then opens the guide window.
  @MainActor
  public static func open(
    _ openWindow: OpenWindowAction,
    windowID: String = Self.windowID,
    prepare: (() -> Void)? = nil
  ) {
    prepare?()
    openWindow(id: windowID)
  }
}

extension View {
  /// Apply to the root view inside the guide `Window`.
  public func deckGuideWindowFrame() -> some View {
    frame(minWidth: DeckGuide.minimumWidth, minHeight: DeckGuide.minimumHeight)
  }
}