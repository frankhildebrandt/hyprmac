// swift-tools-version: 6.2
import Foundation
import PackageDescription

let root = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
let headers: [SwiftSetting] = [
  .unsafeFlags(["-Xcc", "-I\(root.path)/GhosttyVT/.build/vt/include"])
]
let session = Target.Dependency.product(name: "VTSession", package: "GhosttyVT")

let package = Package(
  name: "NativeWindow",
  platforms: [.macOS(.v26)],
  products: [.library(name: "TerminalWindow", targets: ["TerminalWindow", "HyprWindowing"])],
  dependencies: [.package(path: "../GhosttyVT"), .package(path: "../GhosttyMetal")],
  targets: [
    .target(name: "HyprIPC"),
    .target(name: "HyprWindowing", dependencies: ["HyprIPC"]),
    .target(name: "HyprConfig", dependencies: ["HyprIPC"]),
    .target(name: "NativePTY"),
    .executableTarget(name: "HyprTermFixture"),
    .target(
      name: "TerminalWindow",
      dependencies: [
        "NativePTY", "HyprConfig", "HyprIPC", session,
        .product(name: "GhosttySurface", package: "GhosttyMetal"),
      ], swiftSettings: headers
    ),
    .testTarget(
      name: "TerminalWindowTests",
      dependencies: ["TerminalWindow", "HyprTermFixture", "HyprWindowing", "HyprIPC", session],
      swiftSettings: headers),
  ]
)
