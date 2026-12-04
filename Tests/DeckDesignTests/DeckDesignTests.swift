import Foundation
import Testing
@testable import DeckDesign

@Suite struct HexColorTests {
    @Test func parsesSixDigitsWithHash() {
        let c = HexColor("#3ba7ff")
        #expect(c.red == Double(0x3b) / 255)
        #expect(c.green == Double(0xa7) / 255)
        #expect(c.blue == 1)
        #expect(c.alpha == 1)
    }

    @Test func parsesAlpha() {
        let c = HexColor("ffffff9e")
        #expect(c.alpha == Double(0x9e) / 255)
    }

    @Test func expandsShortForms() {
        #expect(HexColor("#fff") == HexColor("#ffffff"))
        #expect(HexColor("f008") == HexColor("ff000088"))
    }

    @Test(arguments: ["", "#12", "zzzzzz", "#1234567"])
    func invalidFallsBackToOpaqueBlack(_ input: String) {
        #expect(HexColor(input) == HexColor("#000000"))
    }
}

@Suite struct DeckThemeTests {
    @Test func hasDeckSuiteThemesIncludingCopyDeck() {
        #expect(DeckTheme.all.map(\.name) == [
            "CopyDeck", "CopyDeck Light", "Snowflake", "Snowflake Light", "Midnight", "Daylight", "Hackerman", "Artisan", "Vishal",
        ])
    }

    @Test func syncUsesSelectedFamilyNotOnlySnowflake() {
        #expect(DeckTheme.synced(family: "CopyDeck", systemIsDark: true).name == "CopyDeck")
        #expect(DeckTheme.synced(family: "CopyDeck", systemIsDark: false).name == "CopyDeck Light")
    }

    @Test func lookupIsCaseInsensitiveAndFallsBackToSnowflake() {
        #expect(DeckTheme.named("midnight").name == "Midnight")
        #expect(DeckTheme.named("does not exist").name == "Snowflake")
    }

    @Test func glassThemesHaveThreeBlobs() {
        for theme in DeckTheme.all where theme.glass {
            #expect(theme.blobs.count == 3, "\(theme.name)")
        }
        #expect(DeckTheme.snowflake.glass)
        #expect(!DeckTheme.daylight.glass)
    }
}

@Suite @MainActor struct ThemeStoreTests {
    private func makeDefaults() -> UserDefaults {
        let name = "DeckDesignTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        return defaults
    }

    @Test func defaultsToSyncWithSystem() {
        let store = DeckThemeStore(defaults: makeDefaults())
        #expect(store.syncWithSystem)
        #expect(["Snowflake", "Snowflake Light"].contains(store.theme.name))
    }

    @Test func selectingAThemeKeepsSyncAndPersistsFamily() {
        let defaults = makeDefaults()
        let store = DeckThemeStore(defaults: defaults)
        store.syncWithSystem = true
        store.select(.copyDeck)
        #expect(store.syncWithSystem)
        #expect(store.themeFamilyKey == "CopyDeck")
        #expect(DeckThemeStore(defaults: defaults).themeFamilyKey == "CopyDeck")
    }
}

@Suite struct RunStatusTests {
    @Test func everyStatusHasLabelAndSymbol() {
        for status in RunStatus.allCases {
            #expect(!status.label.isEmpty)
            #expect(!status.symbol.isEmpty)
        }
        #expect(Set(RunStatus.allCases.map(\.symbol)).count == RunStatus.allCases.count)
    }

    @Test func onlyQueuedAndRunningAreActive() {
        #expect(RunStatus.allCases.filter(\.isActive) == [.queued, .running])
    }
}

@Suite struct FilterAndLogTests {
    @Test func filterIsCaseAndDiacriticInsensitive() {
        #expect("UserControllerTest".matchesFilter("usercontroller"))
        #expect("Perché".matchesFilter("perche"))
        #expect("anything".matchesFilter("  "))
        #expect(!"UserTest".matchesFilter("order"))
    }

    @Test func logLineTones() {
        #expect(LogLineTone("PHP Fatal error: x") == .error)
        #expect(LogLineTone("Warning: deprecated") == .warning)
        #expect(LogLineTone("OK (3 tests)") == .normal)
    }
}
