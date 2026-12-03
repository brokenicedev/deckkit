import DeckLocalization
import SwiftUI

/// Replaces the system Help menu with “{AppName} Help” and ⌘?.
public struct DeckHelpCommands: Commands {
  private let menuTitle: String
  private let windowID: String
  private let prepare: (() -> Void)?

  public init(
    appName: String,
    windowID: String = DeckGuide.windowID,
    prepare: (() -> Void)? = nil
  ) {
    menuTitle = DeckGuide.menuTitle(appName: appName)
    self.windowID = windowID
    self.prepare = prepare
  }

  @Environment(\.openWindow) private var openWindow

  public var body: some Commands {
    CommandGroup(replacing: .help) {
      Button(menuTitle) {
        DeckGuide.open(openWindow, windowID: windowID, prepare: prepare)
      }
      .keyboardShortcut(DeckGuide.keyboardShortcut)
    }
  }
}