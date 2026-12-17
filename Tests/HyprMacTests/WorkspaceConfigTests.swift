import Foundation
import Testing

@testable import HyprMacKit

struct WorkspaceConfigTests {
  private func reload(_ source: String, into settings: inout Settings) throws {
    let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: url) }
    try source.write(to: url, atomically: true, encoding: .utf8)
    try settings.reload(url)
  }

  @Test func luaAssignsAnInitialLayoutAndMonitorToANamedWorkspace() throws {
    var settings = Settings()
    try reload(
      #"workspace("development", { monitor = "main", layout = "master" })"#, into: &settings)
    #expect(settings.workspaceRules["development"]?.monitor == "main")
    #expect(settings.workspaceRules["development"]?.layout == .master)
  }

  @Test func aNumberedWorkspaceDefaultsToDwindleAndUsesACanonicalDisplayID() throws {
    var settings = Settings()
    try reload(
      #"workspace(7, { monitor = "b02f1033-e4e0-4bdb-b4b2-f984a8a82c01" })"#, into: &settings)
    #expect(settings.workspaceRules["7"]?.monitor == "B02F1033-E4E0-4BDB-B4B2-F984A8A82C01")
    #expect(settings.workspaceRules["7"]?.layout == .dwindle)
  }

  @Test(arguments: [
    "workspace('', { monitor = 'main' })",
    "workspace(nil, { monitor = 'main' })",
    "workspace(string.rep('x', 257), { monitor = 'main' })",
    "workspace('web', {})",
    "workspace('web', { monitor = 'portriat' })",
    "workspace('web', { monitor = 'main', layout = 'grid' })",
    "workspace('web', { monitor = 'main', layout = false })",
    "workspace('web', { monitor = 'main', layuot = 'master' })",
    "workspace('web', { monitor = 'main' }, 'extra')",
    "workspace(2, { monitor = 'main' }) workspace('2', { monitor = 'portrait' })",
  ])
  func invalidWorkspaceDeclarationsLeaveTheLastConfigActive(_ invalid: String) throws {
    var settings = Settings()
    try reload("workspace('chat', { monitor = 'portrait' })", into: &settings)
    #expect(throws: CommandError.self) {
      try reload("option('gap', 30) " + invalid, into: &settings)
    }
    #expect(settings.workspaceRules["chat"]?.monitor == "portrait")
    #expect(settings.gap == 8)
  }
}
