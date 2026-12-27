// swift-tools-version:6.0
import PackageDescription

let package = Package(
  name: "SecundOh",
  platforms: [.macOS(.v14)],
  products: [
    .executable(name: "SecundOh", targets: ["SetupApp"]),
    .executable(name: "SecundOhBorders", targets: ["Borders"]),
  ],
  targets: [
    // Runs the scripts and decides what the window offers. No window code.
    .target(name: "SetupCore"),
    .executableTarget(name: "SetupApp", dependencies: ["SetupCore"]),
    // The colored borders: what to mark and where, then the helper that draws them
    .target(name: "BordersCore"),
    .executableTarget(name: "Borders", dependencies: ["BordersCore"]),
    .testTarget(name: "SetupCoreTests", dependencies: ["SetupCore", "BordersCore"]),
  ]
)
