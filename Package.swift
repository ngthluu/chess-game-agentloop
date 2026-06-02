// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "ChessGame",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "ChessGame", targets: ["ChessGameApp"]),
        .library(name: "ChessEngine", targets: ["ChessEngine"]),
        .library(name: "ChessAI", targets: ["ChessAI"]),
        .library(name: "ChessUI", targets: ["ChessUI"]),
    ],
    targets: [
        .target(name: "ChessEngine"),
        .target(name: "ChessAI", dependencies: ["ChessEngine"]),
        .target(
            name: "ChessUI",
            dependencies: ["ChessEngine", "ChessAI"],
            resources: [.process("Resources")]
        ),
        .executableTarget(
            name: "ChessGameApp",
            dependencies: ["ChessEngine", "ChessAI", "ChessUI"]
        ),
        .testTarget(name: "ChessEngineTests", dependencies: ["ChessEngine"]),
        .testTarget(name: "ChessAITests", dependencies: ["ChessAI"]),
        .testTarget(name: "ChessUITests", dependencies: ["ChessUI"]),
    ]
)
