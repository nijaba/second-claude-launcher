// swift-tools-version:6.0
import PackageDescription

let package = Package(
  name: "Secundau",
  platforms: [.macOS(.v14)],
  products: [.executable(name: "Secundau", targets: ["SetupApp"])],
  targets: [
    // Runs the scripts and decides what the window offers. No window code.
    .target(name: "SetupCore"),
    .executableTarget(name: "SetupApp", dependencies: ["SetupCore"]),
    .testTarget(name: "SetupCoreTests", dependencies: ["SetupCore"]),
  ]
)
