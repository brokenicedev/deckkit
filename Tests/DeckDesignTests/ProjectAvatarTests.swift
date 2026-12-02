import Testing
@testable import DeckDesign

@Suite struct ProjectAvatarTests {
    @Test func initials() {
        #expect(ProjectAvatar.initials("testpulse-laravel13") == "TL")
        #expect(ProjectAvatar.initials("Shop API") == "SA")
        #expect(ProjectAvatar.initials("nitrogen") == "NI")
        #expect(ProjectAvatar.initials("  ") == "?")
    }

    @Test func automaticColorIsStableAndFromThePalette() {
        let a = ProjectAvatar.automaticColor("/Users/me/app")
        #expect(a == ProjectAvatar.automaticColor("/Users/me/app"))
        #expect(ProjectAvatar.presets.prefix(8).map(\.hex).contains(a))
        #expect(ProjectAvatar.background(colorHex: "DC2626", seed: "x") == "DC2626")
        #expect(ProjectAvatar.background(colorHex: nil, seed: "x") == ProjectAvatar.automaticColor("x"))
    }

    @Test func contrast() {
        #expect(ProjectAvatar.isLight("FFFFFF"))
        #expect(!ProjectAvatar.isLight("1F2937"))
    }
}
