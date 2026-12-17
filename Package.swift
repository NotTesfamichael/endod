// swift-tools-version: 6.0
import PackageDescription

let package = Package(
  name: "Endod",
  platforms: [.macOS(.v15)],
  targets: [
    .target(name: "EndodCore"),
    .executableTarget(name: "endod", dependencies: ["EndodCore"]),
    .executableTarget(name: "EndodApp", dependencies: ["EndodCore"]),
    .testTarget(name: "EndodCoreTests", dependencies: ["EndodCore"]),
  ],
  swiftLanguageModes: [.v5]
)
