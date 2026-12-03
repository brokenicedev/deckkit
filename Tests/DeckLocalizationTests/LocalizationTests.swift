import Foundation
import Testing
@testable import DeckLocalization

/// The language is global state: run these one at a time and restore English afterwards.
@Suite(.serialized) struct LocalizationTests {
    init() { Localization.language = .english }

    @Test func englishReturnsTheKey() {
        Localization.register(["Hello": "Ciao"], for: .italian)
        #expect(tr("Hello") == "Hello")
    }

    @Test func italianUsesTheAppTable() {
        Localization.register(["Delete {1}": "Elimina {1}"], for: .italian)
        Localization.language = .italian
        defer { Localization.language = .english }
        #expect(tr("Delete {1}", "file") == "Elimina file")
    }

    @Test func missingTranslationFallsBackToEnglish() {
        Localization.language = .italian
        defer { Localization.language = .english }
        #expect(tr("Not translated anywhere") == "Not translated anywhere")
    }

    @Test func kitStringsAreTranslated() {
        Localization.language = .italian
        defer { Localization.language = .english }
        #expect(tr("Theme") == "Tema")
    }

    @Test func appEntriesWinOverKitEntries() {
        Localization.register(["Clear": "Svuota"], for: .italian)
        Localization.language = .italian
        defer { Localization.language = .english }
        #expect(tr("Clear") == "Svuota")
    }

    @Test func laterRegistrationsWin() {
        Localization.register(["Group": "Gruppo"], for: .italian)
        Localization.register(["Group": "Gruppo di lavoro"], for: .italian)
        Localization.language = .italian
        defer { Localization.language = .english }
        #expect(tr("Group") == "Gruppo di lavoro")
    }

    @Test func placeholdersCanBeReordered() {
        Localization.register(["{1} of {2}": "{2}: {1}"], for: .italian)
        Localization.language = .italian
        defer { Localization.language = .english }
        #expect(tr("{1} of {2}", "3", "10") == "10: 3")
    }

    @Test func trCountPicksSingularOrPlural() {
        Localization.register(["1 item": "1 elemento", "{1} items": "{1} elementi"], for: .italian)
        Localization.language = .italian
        defer { Localization.language = .english }
        #expect(trCount(1, one: "1 item", other: "{1} items") == "1 elemento")
        #expect(trCount(4, one: "1 item", other: "{1} items") == "4 elementi")
    }

    @Test func displayNamesAreInTheirOwnLanguage() {
        #expect(AppLanguage.english.displayName == "English")
        #expect(AppLanguage.italian.displayName == "Italiano")
    }
}
