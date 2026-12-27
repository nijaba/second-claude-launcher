// swift-tools-version:6.0
import PackageDescription

let package = Package(
  name: "SecundOh",
  platforms: [.macOS(.v14)],
  products: [
    .executable(name: "SecundOh", targets: ["SetupApp"]),
  ],
  targets: [
    // Runs the scripts, decides what the window offers and which Claude gets a link. No window code.
    .target(name: "SetupCore"),
    // The colored borders: what to mark and where
    .target(name: "BordersCore"),
    .executableTarget(name: "SetupApp", dependencies: ["SetupCore", "BordersCore"]),
    .testTarget(name: "SetupCoreTests", dependencies: ["SetupCore", "BordersCore"]),
  ]
)
