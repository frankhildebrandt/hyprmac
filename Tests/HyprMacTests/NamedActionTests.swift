import Foundation
import Testing

@testable import HyprMacKit

private func load(_ source: String) throws -> Settings {
  let file = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
  defer { try? FileManager.default.removeItem(at: file) }
  try source.write(to: file, atomically: true, encoding: .utf8)
  var settings = Settings()
  try settings.reload(file)
  return settings
}

@Test func aLuaFunctionBecomesANamedActionWithItsCommandsInOrder() throws {
  let settings = try load(
    """
    local function open(...)
      for _, bundle in ipairs({...}) do run("app.open", bundle) end
    end
    action("Morning", function()
      run("workspace.focus", 2)
      open("com.apple.mail", "com.apple.iCal")
    end)
    action("Stats", "app.open_terminal_tool", "stats")
    """)
  #expect(settings.actions.map(\.name) == ["Morning", "Stats"])
  #expect(
    settings.actions.map(\.steps) == [
      [
        ["workspace.focus", "2"], ["app.open", "com.apple.mail"], ["app.open", "com.apple.iCal"],
      ], [["app.open_terminal_tool", "stats"]],
    ])
}

@Test func aShortcutMayRunAnActionThatIsDefinedFurtherDown() throws {
  let settings = try load(
    "bind('ctrl+alt+x','action.run','Tidy') action('Tidy','layout.set','master')")
  #expect(settings.bindings["ctrl+alt+x"] == ["action.run", "Tidy"])
}

@Test(arguments: [
  "action('', 'config.reload')",
  "action('Empty', function() end)",
  "action('Missing')",
  "action('Twice','config.reload') action('Twice','config.reload')",
  "action('Unknown','window.explode')",
  "action('Invalid', function() run('layout.set','spiral') end)",
  "action('Loop','action.run','Loop')",
  "action('Outer', function() action('Inner','config.reload') end)",
  "run('config.reload')",
  "bind('ctrl+alt+x','action.run','Typo')",
])
func anInvalidActionRejectsTheConfiguration(_ source: String) {
  #expect(throws: CommandError.self) { try load(source) }
}
