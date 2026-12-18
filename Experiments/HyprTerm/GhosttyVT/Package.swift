// swift-tools-version: 6.2
import Foundation
import PackageDescription

let vt = URL(filePath: #filePath).deletingLastPathComponent().appending(path: ".build/vt").path
let headers: [SwiftSetting] = [.unsafeFlags(["-Xcc", "-I\(vt)/include"])]

let package = Package(
  name: "GhosttyVT",
  platforms: [.macOS(.v26)],
  products: [.library(name: "VTSession", targets: ["VTSession"])],
  targets: [
    .target(name: "Native", cSettings: [.unsafeFlags(["-I\(vt)/include"])]),
    .target(name: "VTSession", dependencies: ["Native"], swiftSettings: headers),
    .executableTarget(
      name: "Probe", dependencies: ["Native", "VTSession"], swiftSettings: headers,
      linkerSettings: [.unsafeFlags(["\(vt)/lib/libghostty-vt.a"])]
    ),
    .testTarget(name: "ProbeTests", dependencies: ["Probe", "VTSession"], swiftSettings: headers),
  ]
)
