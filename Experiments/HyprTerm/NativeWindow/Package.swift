// swift-tools-version: 6.2
import PackageDescription

let package = Package(
  name: "NativeWindow",
  platforms: [.macOS(.v26)],
  products: [.library(name: "TerminalWindow", targets: ["TerminalWindow"])],
  targets: [
    .target(name: "TerminalWindow"),
    .testTarget(name: "TerminalWindowTests", dependencies: ["TerminalWindow"]),
  ]
)
