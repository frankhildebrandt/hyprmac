// swift-tools-version: 6.2
import Foundation
import PackageDescription

let root = URL(filePath: #filePath).deletingLastPathComponent()
let vt = root.deletingLastPathComponent().appending(path: "GhosttyVT/.build/vt").path
let metal = root.appending(path: ".build/native/lib/libhypr-metal.a").path
let headers: [SwiftSetting] = [.unsafeFlags(["-Xcc", "-I\(vt)/include"])]
let session = Target.Dependency.product(name: "VTSession", package: "GhosttyVT")

let package = Package(
  name: "GhosttyMetal",
  platforms: [.macOS(.v26)],
  dependencies: [.package(path: "../GhosttyVT")],
  targets: [
    .target(name: "Pattern"),
    .systemLibrary(name: "MetalBridge"),
    .executableTarget(
      name: "PTYProbe", dependencies: [session, "Pattern"], swiftSettings: headers,
      linkerSettings: [.unsafeFlags(["\(vt)/lib/libghostty-vt.a"])]
    ),
    .executableTarget(
      name: "MetalProbe", dependencies: [session, "Pattern", "MetalBridge"], swiftSettings: headers,
      linkerSettings: [
        .unsafeFlags([metal, "-Xlinker", "-dead_strip"]), .linkedLibrary("c++"),
        .linkedFramework("Metal"), .linkedFramework("CoreText"), .linkedFramework("CoreGraphics"),
        .linkedFramework("IOSurface"), .linkedFramework("QuartzCore"),
      ]
    ),
    .testTarget(
      name: "MetalProbeTests", dependencies: ["MetalProbe", session, "Pattern"],
      swiftSettings: headers),
  ]
)
