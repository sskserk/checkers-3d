// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Checkers",
    platforms: [.macOS(.v14)],
    products: [
        // Pure game rules + computer opponent. No UI dependencies.
        .library(name: "CheckersEngine", targets: ["CheckersEngine"]),
        // Reusable SceneKit UI kit: scenes, board, pieces, buttons, labels, panels, HUD.
        .library(name: "CheckersUI", targets: ["CheckersUI"]),
        // The macOS app that wires everything together.
        .executable(name: "Checkers", targets: ["CheckersApp"]),
    ],
    targets: [
        .target(name: "CheckersEngine"),
        .target(name: "CheckersUI", dependencies: ["CheckersEngine"]),
        .executableTarget(name: "CheckersApp", dependencies: ["CheckersUI", "CheckersEngine"]),
        .testTarget(name: "CheckersEngineTests", dependencies: ["CheckersEngine"]),
    ],
    swiftLanguageModes: [.v5]
)
