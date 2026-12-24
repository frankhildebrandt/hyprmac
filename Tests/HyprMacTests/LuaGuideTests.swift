import Foundation
import Testing

@testable import HyprMacKit

struct LuaGuideTests {
  private func guide() throws -> String {
    let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
      .appendingPathComponent("../../Docs/Lua.md")
    return try String(contentsOf: url, encoding: .utf8)
  }

  private func examples() throws -> [String] {
    try guide().matches(of: /```lua\n(?s:(.*?))\n```/).map { String($0.1) }
  }

  @Test func eachLuaExampleLoadsAsAStandaloneConfiguration() throws {
    let sources = try examples()
    try #require(!sources.isEmpty)
    for source in sources {
      #expect(throws: Never.self, "\(source)") { _ = try Settings.load(source) }
    }
  }

  @Test func followingTheGuideInOrderCreatesAWorkingConfiguration() throws {
    let settings = try Settings.load(examples().joined(separator: "\n"))
    #expect(settings.bindings["ctrl+alt+m"] == ["layout.set", "master"])
    #expect(settings.bindings["ctrl+alt+shift+3"] == ["window.move", "focused", "3"])
    #expect(settings.bindings["ctrl+alt+c"] == ["workspace.focus", "code"])
    #expect(settings.bindings["ctrl+alt+cmd+return"] == ["app.new_terminal"])
    #expect(settings.workspaceRules["code"]?.layout == .master)
    let rows = try #require(settings.workspaceRules["6"]?.apps?.rows)
    #expect(rows.map(\.weight) == [37, 37, 26])
    #expect(
      rows.map(\.apps) == [
        ["com.example.a"], ["com.example.b"], ["com.example.c", "com.example.d"],
      ])
    #expect(settings.actions.map(\.name) == ["Morning", "Calendar"])
  }

  @Test func theBindingReferenceCoversEveryCommandWithValidArguments() throws {
    let rows = try guide().matches(of: /\| `("[^`\n]+)` \|/)
    var commands = Set<String>()
    for row in rows {
      let settings = try Settings.load(
        #"action("Calendar", "config.reload") bind("ctrl+alt+x", \#(row.1))"#)
      commands.insert(try #require(settings.bindings["ctrl+alt+x"]?.first))
    }
    #expect(commands == Set(Command.all.map(\.name)))
  }
}
