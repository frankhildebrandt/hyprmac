import Foundation
import TerminalWindow
import Testing

@Suite(
  .enabled(
    if: FileManager.default.isExecutableFile(
      atPath: "/opt/homebrew/opt/luajit/bin/luajit")))
struct ToolSettingsTests {
  func read(_ source: String) throws -> WindowSettings {
    let file = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: file) }
    try source.write(to: file, atomically: true, encoding: .utf8)
    return WindowSettings(config: file)
  }

  @Test func aNamedToolCanCoexistWithTheSessionPickerInPersonalLua() throws {
    let settings = try read(
      """
      tool("stats", { program = "btop" })
      bind("cmd+p", "terminal.session.show")
      """)
    #expect(settings.sessionKey == "p")
  }
}

extension ToolSettingsTests {
  @Test func toolOptionsPreserveExactArgumentsAndOverrideWindowReuse() throws {
    let settings = try read(
      """
      tool("stats", { program = "btop" })
      tool("edit", { program = "/opt/homebrew/bin/nvim", directory = "~/My Code",
        args = { "two words", "$HOME", "; echo", "", "Übung.md" }, reuse = false })
      """)
    try #require(settings.tools.map(\.name) == ["stats", "edit"])
    let stats = settings.tools[0]
    #expect(stats.program == "btop")
    #expect(stats.arguments.isEmpty)
    #expect(stats.directory == nil)
    #expect(stats.reuse)
    let edit = settings.tools[1]
    #expect(edit.program == "/opt/homebrew/bin/nvim")
    #expect(edit.directory == "~/My Code")
    #expect(edit.arguments == ["two words", "$HOME", "; echo", "", "Übung.md"])
    #expect(!edit.reuse)
  }
}

extension ToolSettingsTests {
  @Test func malformedToolDeclarationsNeverRegisterPartialLaunches() throws {
    for invalid in [
      "tool('stats', {program='other'})",
      "tool('../prog', {program='btop'})", "tool('x', {program='./something'})",
      "tool('x', {program='ls -l'})", "tool('x', {program='btop', reuse='false'})",
      "tool('x', {program='btop', directory='.'})", "tool('x', {program='btop', directory=''})",
      "tool('x', {program='btop', working_directory='/tmp'})",
      "tool('x', {program='btop', args={ 2 }})",
      "tool('x', {program='btop', args={ [2]='hole' }})",
      "tool('x', {program='btop', args={ key='named' }})",
      "tool('x', {program='btop', args=false})",
    ] {
      let settings = try read("tool('stats', { program = 'btop' })\n" + invalid)
      #expect(settings.tools.isEmpty, "\(invalid)")
    }
  }
}
