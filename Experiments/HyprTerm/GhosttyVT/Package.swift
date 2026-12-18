// swift-tools-version: 6.2
import Foundation
import PackageDescription

let vt = URL(filePath: #filePath).deletingLastPathComponent().appending(path: ".build/vt").path
let headers: [SwiftSetting] = [.unsafeFlags(["-Xcc", "-I\(vt)/include"])]

let package = Package(
  name: "GhosttyVT",
  platforms: [.macOS(.v26)],
  targets: [
    .target(name: "Native", cSettings: [.unsafeFlags(["-I\(vt)/include"])]),
    .executableTarget(
      name: "Probe", dependencies: ["Native"], swiftSettings: headers,
      linkerSettings: [.unsafeFlags(["\(vt)/lib/libghostty-vt.a"])]
    ),
    .testTarget(name: "ProbeTests", dependencies: ["Probe"], swiftSettings: headers),
  ]
)
