// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "Huddle",
    platforms: [.macOS(.v14)],
    targets: [
        // The menu bar app.
        .executableTarget(name: "Huddle", path: "Sources/Huddle"),
        // Tiny app copied into every group's Dock tile.
        .executableTarget(name: "HuddleLauncher", path: "Sources/HuddleLauncher")
    ]
)
