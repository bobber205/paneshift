// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "PaneShift",
    platforms: [.macOS(.v13)],
    targets: [
        .target(name: "WindowGeometry"),
        .executableTarget(name: "PaneShift", dependencies: ["WindowGeometry"]),
        .testTarget(name: "WindowGeometryTests", dependencies: ["WindowGeometry"]),
    ]
)
