// swift-tools-version: 6.2
import PackageDescription

let package = Package(
  name: "TmuxExperiment",
  platforms: [.macOS(.v26)],
  targets: [
    .executableTarget(name: "Fixture"),
    .executableTarget(name: "TmuxProbe"),
    .testTarget(name: "TmuxProbeTests", dependencies: ["TmuxProbe", "Fixture"]),
  ]
)
