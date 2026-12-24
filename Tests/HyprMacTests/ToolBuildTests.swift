import Foundation
import HyprIPC
import Testing

@testable import HyprMacKit

private let project = URL(filePath: #filePath).deletingLastPathComponent()
  .deletingLastPathComponent().deletingLastPathComponent()
private let xcodegen = "/opt/homebrew/bin/xcodegen"

@Test func aBundleCheckReadsOnlyTheGivenProductEvenOnAnEmptyBuildMachine() throws {
  let fixture = try ToolFixture()
  let contents = try fixture.install(.avatar, catalog: sampleCatalog([sampleTool()]))
  try fixture.install(.voice)
  let cli = try #require(fixture.client([]).executableURL)
  let task = Process()
  task.executableURL = URL(filePath: "/bin/bash")
  task.currentDirectoryURL = project
  task.environment = ["PATH": "/usr/bin:/bin", "HYPRMAC_TEST_SESSION": fixture.session.uuidString]
  task.arguments = ["scripts/bundle-help.sh", contents.deletingLastPathComponent().path, cli.path]
  let pipe = Pipe()
  task.standardOutput = pipe
  try task.run()
  let data = pipe.fileHandleForReading.readDataToEndOfFile()
  task.waitUntilExit()
  try #require(task.terminationStatus == 0)
  let text = String(decoding: data, as: UTF8.self)
  #expect(text.contains("avatar light fade <seconds> <animate>"))
  #expect(!text.contains("voice status"))
}

@Test(
  .enabled(if: FileManager.default.isExecutableFile(atPath: xcodegen)),
  arguments: ["project.yml", "Experiments/HyprTerm/NativeWindow/project.yml"])
func everyNativeAppDeclaresACatalogInItsBuildResources(_ specification: String) throws {
  let task = Process()
  task.executableURL = URL(filePath: xcodegen)
  task.currentDirectoryURL = project
  task.arguments = ["dump", "--type", "parsed-json", "--no-env", "--spec", specification]
  let pipe = Pipe()
  task.standardOutput = pipe
  try task.run()
  let data = pipe.fileHandleForReading.readDataToEndOfFile()
  task.waitUntilExit()
  try #require(task.terminationStatus == 0)
  let spec = try #require(try JSONSerialization.jsonObject(with: data) as? Message)
  let targets = try #require(spec["targets"] as? [String: Message])
  for (name, target) in targets where target["type"] as? String == "application" {
    let scripts = target["postbuildScripts"] as? [Message] ?? []
    let outputs = scripts.flatMap { $0["outputFiles"] as? [String] ?? [] }
    let expected = "$(TARGET_BUILD_DIR)/$(UNLOCALIZED_RESOURCES_FOLDER_PATH)/HyprTools.json"
    #expect(outputs.contains(expected), "\(name) does not bundle its tool catalog")
  }
}

@Test(arguments: ToolApp.allCases)
func buildToolWritesTheSamePublicCatalogAsTheRunningApplication(_ app: ToolApp) throws {
  let fixture = try ToolFixture()
  let contents = try fixture.install(app)
  let resources = contents.appending(path: "Resources")
  let task = Process()
  let products = Bundle(for: ToolFixture.self).bundleURL.deletingLastPathComponent()
  task.executableURL = products.appending(path: "HyprToolCatalog")
  task.arguments = [app.rawValue, resources.path]
  try task.run()
  task.waitUntilExit()
  try #require(task.terminationStatus == 0)
  let data = try Data(contentsOf: resources.appending(path: "HyprTools.json"))
  #expect(try data == app.catalog())
  let commands = ToolDiscovery(session: fixture.session).commands()
  #expect(commands.map(\.name) == app.actions.map(\.name))
}
