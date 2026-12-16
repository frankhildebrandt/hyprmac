// swift-tools-version: 6.2

import PackageDescription

let package = Package(
  name: "WindowAnimation",
  platforms: [.macOS(.v26)],
  targets: [
    .executableTarget(name: "WindowAnimation"),
    .testTarget(name: "WindowAnimationTests", dependencies: ["WindowAnimation"]),
  ]
)
