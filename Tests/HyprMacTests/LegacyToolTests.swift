import Foundation
import HyprIPC
import Testing

@testable import HyprMacKit

private let workspaceActions = [
  Action("workspace.set_apps", ["workspace", "apps"], "Set app rows"),
  Action("workspace.clear_apps", ["workspace"], "Clear app rows"),
]

private func newerClient(_ app: ToolApp) -> [Action] {
  guard app == .desktop else { return app.actions }
  return app.actions.filter { !workspaceActions.map(\.name).contains($0.name) } + workspaceActions
}

@Test func legacyDesktopToolsExcludeCommandsAddedAfterCatalogSupport() throws {
  let fixture = try ToolFixture()
  let discovery = ToolDiscovery(session: fixture.session, builtIns: newerClient)
  func checkLegacy(_ client: ToolDiscovery) throws {
    let names = try client.commands(for: "workspace").map(\.name)
    #expect(names.contains("workspace.set_rule"))
    #expect(!names.contains("workspace.set_apps"))
    #expect(!names.contains("workspace.clear_apps"))
  }

  try fixture.install(.desktop)
  try checkLegacy(discovery)
  try checkLegacy(
    ToolDiscovery(
      session: fixture.session, processes: { $0 == .desktop ? [123] : [] }, builtIns: newerClient))

  let directory = Endpoint.desktop.directory(session: fixture.session)
  let server = try LocalServer(directory: directory) { line in
    Wire.reply(line, commands: []) { _ in [:] }
  }
  defer { server.stop() }
  try checkLegacy(discovery)

  let isolated = ToolDiscovery(session: UUID(), builtIns: newerClient)
  #expect(try isolated.commands(for: "workspace").map(\.name).contains("workspace.set_apps"))
  #expect(isolated.commands().map(\.name).contains("workspace.clear_apps"))
}

/// The released HyprVoice 0.2.0 has no catalog and answers these with an unknown method.
@Test func aVoiceAppWithoutACatalogHidesTheCommandsItNeverHad() throws {
  let fixture = try ToolFixture()
  let directory = Endpoint.voice.directory(session: fixture.session)
  let server = try LocalServer(directory: directory) { line in
    Wire.reply(line, commands: []) { _ in [:] }
  }
  defer { server.stop() }
  let names = try ToolDiscovery(session: fixture.session).commands(for: "voice").map(\.name)
  #expect(names.contains("voice.preference"))
  #expect(
    Set(names).isDisjoint(with: [
      "voice.context", "voice.dictionary", "voice.reset_usage", "voice.word.favorite",
      "voice.word.remove", "voice.word.set",
    ]))
}

/// New actions must be added to the catalog-only set, not to the pre-catalog baseline.
@Test func legacyInstallationsKeepTheirOriginalToolCounts() throws {
  let fixture = try ToolFixture()
  let discovery = ToolDiscovery(session: fixture.session)
  let counts: [ToolApp: Int] = [.desktop: 36, .browser: 56, .terminal: 16, .voice: 16, .avatar: 37]
  for app in ToolApp.allCases { try fixture.install(app) }
  let tools = discovery.commands()
  for app in ToolApp.allCases {
    #expect(tools.filter { ToolApp(method: $0.name) == app }.count == counts[app])
  }
}

@Test func aCurrentDesktopCanPublishCatalogOnlyCommands() throws {
  let fixture = try ToolFixture()
  let directory = Endpoint.desktop.directory(session: fixture.session)
  let server = try LocalServer(directory: directory) { line in
    Wire.reply(line, commands: workspaceActions, app: .desktop) { _ in [:] }
  }
  defer { server.stop() }
  let discovery = ToolDiscovery(session: fixture.session)
  #expect(discovery.commands().map(\.name) == ["workspace.set_apps", "workspace.clear_apps"])
}
