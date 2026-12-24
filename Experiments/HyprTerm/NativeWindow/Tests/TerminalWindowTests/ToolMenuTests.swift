import AppKit
import TerminalWindow
import Testing

extension ToolSettingsTests {
  @Test @MainActor func theMenuUsesExplicitToolShortcutsInDeclarationOrder() throws {
    let app = NSApplication.shared
    try #require(app.windows.isEmpty)
    defer { #expect(app.windows.isEmpty) }
    let settings = try read(
      """
      bind("cmd+alt+b", "app.open_terminal_tool", "monitor")
      tool("monitor", { program = "btop" })
      tool("edit", { program = "nvim", reuse = false })
      tool("logs", { program = "tail" })
      bind("ctrl+shift+1", "app.open_terminal_tool", "edit")
      bind("cmd+p", "terminal.session.show")
      """)
    var selected: [String] = []
    let menu = terminalMenu(settings, tool: { selected.append($0) })
    let tools = try #require(menu.item(withTitle: "Tools")?.submenu)
    #expect(tools.items.map(\.title) == ["monitor", "edit", "logs"])
    #expect(tools.items.map(\.keyEquivalent) == ["b", "1", ""])
    #expect(tools.items[0].keyEquivalentModifierMask == [.command, .option])
    #expect(tools.items[1].keyEquivalentModifierMask == [.control, .shift])
    tools.performActionForItem(at: 0)
    tools.performActionForItem(at: 1)
    #expect(selected == ["monitor", "edit"])
    #expect(settings.sessionKey == "p")
    let plain = try read("")
    #expect(terminalMenu(plain).item(withTitle: "Tools") == nil)
  }

  /// AppKit matches one key press against one character, never against the name of a key.
  @Test @MainActor func pageKeysOpenToolsFromTheMenu() throws {
    let settings = try read(
      """
      tool("older", { program = "less" })
      tool("newer", { program = "tail" })
      bind("cmd+pageup", "app.open_terminal_tool", "older")
      bind("cmd+pagedown", "app.open_terminal_tool", "newer")
      """)
    let tools = try #require(terminalMenu(settings).item(withTitle: "Tools")?.submenu)
    let keys = [NSPageUpFunctionKey, NSPageDownFunctionKey].compactMap(UnicodeScalar.init)
    #expect(tools.items.map(\.keyEquivalent) == keys.map(String.init))
  }
}

extension ToolSettingsTests {
  @Test func aLocalToolKeyMustExistAndNeverStealAnotherKey() throws {
    let tools = """
      tool("a", {program="btop"})
      tool("b", {program="nvim"})
      """
    for invalid in [
      "bind('cmd+p','app.open_terminal_tool','a')\nbind('cmd+p','terminal.session.show')",
      "bind('cmd+c','terminal.copy')\nbind('cmd+C','app.open_terminal_tool','b')",
      "bind('cmd+v','terminal.paste')\nbind('cmd+v','app.open_terminal_tool','a')",
      "bind('cmd+b','app.open_terminal_tool','missing')",
      "bind('cmd+alt+x','app.open_terminal_tool','a')\nbind('option+cmd+x','app.open_terminal_tool','b')",
      "bind('cmd+t','app.open_terminal_tool','a')\nbind('cmd+m','app.open_terminal_tool','a')",
      "bind('t','app.open_terminal_tool','a')",
    ] {
      let settings = try read(tools + "\n" + invalid)
      #expect(settings.tools.isEmpty, "\(invalid)")
    }
  }
}
