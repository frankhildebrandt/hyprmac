import Foundation
import HyprIPC
import Testing

@testable import HyprMacKit

private let xcodegen = "/opt/homebrew/bin/xcodegen"

@Test func aBundleCheckReadsOnlyTheGivenProductEvenOnAnEmptyBuildMachine() throws {
  let fixture = try ToolFixture()
  let contents = try fixture.install(.avatar, catalog: sampleCatalog([sampleTool()]))
  try fixture.install(.voice)
  let cli = try #require(fixture.client([]).executableURL)
  let result = try run(
    "/bin/bash", ["scripts/bundle-help.sh", contents.deletingLastPathComponent().path, cli.path],
    environment: ["PATH": "/usr/bin:/bin", "HYPRMAC_TEST_SESSION": fixture.session.uuidString])
  try #require(result.status == 0)
  let text = String(decoding: result.output, as: UTF8.self)
  #expect(text.contains("avatar light fade <seconds> <animate>"))
  #expect(!text.contains("voice status"))
}

@Test(
  .enabled(if: FileManager.default.isExecutableFile(atPath: xcodegen)),
  arguments: ["project.yml", "Experiments/HyprTerm/NativeWindow/project.yml"])
func everyNativeAppDeclaresACatalogInItsBuildResources(_ specification: String) throws {
  let result = try run(
    xcodegen, ["dump", "--type", "parsed-json", "--no-env", "--spec", specification])
  try #require(result.status == 0)
  let spec = try #require(try JSONSerialization.jsonObject(with: result.output) as? Message)
  let targets = try #require(spec["targets"] as? [String: Message])
  let apps = targets.filter { $0.value["type"] as? String == "application" }
  try #require(!apps.isEmpty)
  for (name, target) in apps {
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
  let products = Bundle(for: ToolFixture.self).bundleURL.deletingLastPathComponent()
  let tool = products.appending(path: "HyprToolCatalog").path
  try #require(try run(tool, [app.rawValue, resources.path]).status == 0)
  let data = try Data(contentsOf: resources.appending(path: "HyprTools.json"))
  #expect(try data == app.catalog())
  let commands = ToolDiscovery(session: fixture.session).commands()
  #expect(commands.map(\.name) == app.actions.map(\.name))
}
