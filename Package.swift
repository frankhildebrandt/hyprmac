// swift-tools-version: 6.2
import PackageDescription

let package = Package(
  name: "HyprMac",
  platforms: [.macOS(.v26)],
  products: [
    .library(name: "HyprMacKit", targets: ["HyprMacKit"]),
    .executable(name: "hyprmacctl", targets: ["hyprmacctl"]),
  ],
  targets: [
    .target(name: "HyprMacKit"),
    .executableTarget(name: "hyprmacctl", dependencies: ["HyprMacKit"]),
    .testTarget(name: "HyprMacTests", dependencies: ["HyprMacKit"]),
  ]
)
