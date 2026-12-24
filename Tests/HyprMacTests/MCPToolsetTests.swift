import Foundation
import HyprIPC
import Synchronization
import Testing

@testable import HyprMacKit

@Test func avatarToolsetListsOnlyTheInstalledAvatarCatalog() throws {
  let fixture = try ToolFixture()
  try fixture.install(.voice)
  try fixture.install(.avatar, catalog: sampleCatalog([sampleTool()]))
  let client = try ToolConnection(fixture, toolsets: "avatar")
  let tools = try client.list()
  #expect(tools.compactMap { $0["name"] as? String } == ["avatar_light_fade"])
}

@Test func combinedToolsetsPreserveAppOrderAndSchemasWithoutDuplicates() throws {
  let fixture = try ToolFixture()
  let desktop = [sampleTool("app.arrange"), sampleTool("workspace.arrange")]
  try fixture.install(.desktop, catalog: sampleCatalog(desktop, app: .desktop))
  try fixture.install(.avatar, catalog: sampleCatalog([sampleTool()]))
  let expected = try ToolConnection(fixture).list()
  try fixture.install(.voice)
  let client = try ToolConnection(fixture, toolsets: "avatar,windows,avatar")
  let tools = try client.list()
  #expect(
    tools.compactMap { $0["name"] as? String }
      == ["app_arrange", "workspace_arrange", "avatar_light_fade"])
  #expect(try tools.map(Wire.encode) == expected.map(Wire.encode))
}

@Test func staticTestSessionsKeepOnlyTheSelectedBuiltInActions() throws {
  let fixture = try ToolFixture()
  try FileManager.default.removeItem(at: fixture.applications)
  let client = try ToolConnection(fixture, toolsets: "avatar")
  let tools = try client.list()
  #expect(tools.compactMap { $0["name"] as? String } == ToolApp.avatar.actions.map(\.tool))
}

@Test func directLookupInAStaticTestSessionExcludesUnselectedApps() throws {
  let discovery = ToolDiscovery(session: UUID(), apps: [.avatar])
  #expect(try discovery.commands(for: "voice").isEmpty)
  #expect(try discovery.commands(for: "avatar") == ToolApp.avatar.actions)
}

@Test(arguments: [
  ("avatar", ToolApp.avatar), ("windows", .desktop), ("browser", .browser),
  ("terminal", .terminal), ("voice", .voice),
])
func eachToolsetIncludesItsWholeLegacyApp(_ toolset: String, _ app: ToolApp) throws {
  let fixture = try ToolFixture()
  for candidate in ToolApp.allCases { try fixture.install(candidate) }
  let client = try ToolConnection(fixture, toolsets: toolset)
  let tools = try client.list()
  let discovery = ToolDiscovery(session: fixture.session)
  #expect(tools.compactMap { $0["name"] as? String } == discovery.legacyCommands(app).map(\.tool))
}

@Test func discoveryChecksProcessesOncePerSelectedAppWithoutASocket() throws {
  let fixture = try ToolFixture()
  let probes = Mutex([ToolApp]())
  let discovery = ToolDiscovery(session: fixture.session, apps: [.avatar, .avatar]) { app in
    probes.withLock { $0.append(app) }
    return [123]
  }
  let tools = discovery.commands()
  try #require(probes.withLock { $0 } == [.avatar])
  #expect(tools.map(\.tool) == discovery.legacyCommands(.avatar).map(\.tool))
}
