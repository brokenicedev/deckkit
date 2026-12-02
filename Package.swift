// swift-tools-version: 6.0
import PackageDescription

/// Shared building blocks for the Deck suite (TestDeck, and in future LaraDeck / AgentDeck).
/// Each module is independent: an app imports only what it needs.
let package = Package(
    name: "DeckKit",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "DeckDesign", targets: ["DeckDesign"]),
        .library(name: "DeckProcess", targets: ["DeckProcess"]),
        .library(name: "DeckGit", targets: ["DeckGit"]),
    ],
    targets: [
        .target(name: "DeckDesign"),
        .testTarget(name: "DeckDesignTests", dependencies: ["DeckDesign"]),
        .target(name: "DeckProcess"),
        .testTarget(name: "DeckProcessTests", dependencies: ["DeckProcess"]),
        .target(name: "DeckGit", dependencies: ["DeckProcess"]),
        .testTarget(name: "DeckGitTests", dependencies: ["DeckGit", "DeckProcess"]),
    ]
)
