import DeckLocalization
import Foundation
import Testing
@testable import DeckDesign

@Suite(.serialized) struct DeckGuideTests {
  init() { Localization.language = .english }

  @Test func windowIDIsStable() {
    #expect(!DeckGuide.windowID.isEmpty)
    #expect(DeckGuide.windowID == "deck.guide")
  }

  @Test func menuTitleInEnglish() {
    #expect(DeckGuide.menuTitle(appName: "CopyDeck") == "CopyDeck Help")
  }

  @Test func menuTitleInItalian() {
    Localization.language = .italian
    defer { Localization.language = .english }
    #expect(DeckGuide.menuTitle(appName: "AgentDeck") == "Guida di AgentDeck")
  }

  @Test func guideWindowDimensions() {
    #expect(DeckGuide.defaultWidth == 980)
    #expect(DeckGuide.defaultHeight == 680)
    #expect(DeckGuide.minimumWidth == 820)
    #expect(DeckGuide.minimumHeight == 560)
  }
}