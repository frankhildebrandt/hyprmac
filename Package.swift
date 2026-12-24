// swift-tools-version: 6.2
import PackageDescription

let package = Package(
  name: "HyprMac",
  platforms: [.macOS(.v26)],
  products: [
    .library(name: "HyprVoiceKit", targets: ["HyprVoice"]),
    .library(name: "HyprBrowserApp", targets: ["HyprBrowserApp"]),
    .library(name: "HyprAvatarApp", targets: ["HyprAvatarApp"]),
    .library(name: "HyprMacKit", targets: ["HyprMacKit"]),
    .executable(name: "hyprmacctl", targets: ["hyprmacctl"]),
  ],
  targets: [
    .target(name: "HyprDictation", dependencies: ["HyprIPC"]),
    .target(name: "HyprOAuth"),
    .target(
      name: "HyprVoice", dependencies: ["HyprConfig", "HyprIPC", "HyprDictation", "HyprOAuth"]),
    .testTarget(
      name: "HyprVoiceTests", dependencies: ["HyprVoice", "HyprIPC", "HyprConfig", "HyprDictation"]),
    .target(name: "HyprIPC"),
    .target(name: "HyprWindowing", dependencies: ["HyprIPC"]),
    .target(name: "HyprT3", dependencies: ["HyprOAuth"]),
    .testTarget(name: "HyprT3Tests", dependencies: ["HyprT3", "HyprOAuth"]),
    .target(name: "HyprConfig", dependencies: ["HyprIPC"]),
    .target(name: "HyprBrowserControl", dependencies: ["HyprIPC"]),
    .target(
      name: "HyprBrowserKit",
      dependencies: ["HyprT3", "HyprIPC", "HyprBrowserControl", "HyprConfig"]),
    .target(
      name: "HyprBrowserApp",
      dependencies: [
        "HyprT3", "HyprBrowserKit", "HyprIPC", "HyprBrowserControl", "HyprConfig", "HyprWindowing",
      ]),
    .target(name: "HyprAvatarControl", dependencies: ["HyprIPC"]),
    .target(
      name: "HyprAvatarApp",
      dependencies: ["HyprAvatarControl", "HyprIPC", "HyprConfig", "HyprWindowing"]),
    .testTarget(
      name: "HyprAvatarTests",
      dependencies: ["HyprAvatarApp", "HyprAvatarControl", "HyprIPC", "HyprConfig", "HyprMacKit"]),
    .target(
      name: "HyprMacKit",
      dependencies: [
        "HyprIPC", "HyprAvatarControl", "HyprBrowserControl", "HyprConfig", "HyprDictation",
        "HyprWindowing",
      ], resources: [.embedInCode("Version.xcconfig")]),
    .executableTarget(name: "hyprmacctl", dependencies: ["HyprMacKit"]),
    .executableTarget(name: "HyprToolCatalog", dependencies: ["HyprMacKit", "HyprIPC"]),
    .testTarget(
      name: "HyprBrowserAppTests",
      dependencies: [
        "HyprT3", "HyprBrowserApp", "HyprBrowserKit", "HyprBrowserControl", "HyprConfig",
        "HyprIPC", "HyprWindowing",
      ]),
    .testTarget(
      name: "LocalizationTests",
      dependencies: [
        "HyprConfig", "HyprMacKit", "HyprBrowserKit", "HyprBrowserApp", "HyprBrowserControl",
        "HyprT3",
      ]),
    .testTarget(
      name: "HyprMacTests",
      dependencies: ["HyprMacKit", "HyprAvatarControl", "HyprIPC", "HyprConfig", "HyprWindowing"]),
    .testTarget(
      name: "HyprBrowserTests",
      dependencies: ["HyprT3", "HyprBrowserKit", "HyprIPC", "HyprBrowserControl", "HyprConfig"]),
  ]
)
