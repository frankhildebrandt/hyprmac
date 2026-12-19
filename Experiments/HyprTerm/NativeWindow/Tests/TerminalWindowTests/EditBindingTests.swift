import AppKit
import TerminalWindow
import Testing

private let lua = FileManager.default.isExecutableFile(
  atPath: "/opt/homebrew/opt/luajit/bin/luajit")

@Test(.enabled(if: lua)) @MainActor
func theEditMenuRoutesConfiguredKeysToTheFirstResponder() throws {
  let config = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
  defer { try? FileManager.default.removeItem(at: config) }
  for keys in [("c", "v"), ("j", "p"), ("", "")] {
    let source =
      keys.0.isEmpty
      ? ""
      : """
      bind('cmd+\(keys.0)', 'terminal.copy')
      bind('cmd+\(keys.1)', 'terminal.paste')
      """
    try source.write(to: config, atomically: true, encoding: .utf8)
    let menu = terminalMenu(WindowSettings(config: config))
    let edit = try #require(menu.item(withTitle: "Edit")?.submenu)
    #expect(edit.title == "Edit")
    #expect(edit.items.map(\.action) == [#selector(NSText.copy(_:)), #selector(NSText.paste(_:))])
    #expect(edit.items.map(\.keyEquivalent) == [keys.0, keys.1])
    #expect(edit.items.allSatisfy { $0.keyEquivalentModifierMask == .command && $0.target == nil })
  }
}

@Test(.enabled(if: lua))
func terminalClipboardBindingsCoexistWithCloseAndPersonalSettings() throws {
  let config = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
  defer { try? FileManager.default.removeItem(at: config) }
  try """
  bind("cmd+w", "app.close_terminal")
  bind("cmd+c", "terminal.copy")
  bind("cmd+v", "terminal.paste")
  option("background_opacity", 0.8)
  """.write(to: config, atomically: true, encoding: .utf8)
  let settings = WindowSettings(config: config)
  #expect(settings.closeKey == "w")
  #expect(settings.copyKey == "c")
  #expect(settings.pasteKey == "v")
  #expect(settings.backgroundOpacity == 0.8)
}

@Test(.enabled(if: lua))
func editKeysCanBeReboundButNeverShadowAnotherMenuAction() throws {
  let config = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
  defer { try? FileManager.default.removeItem(at: config) }
  #expect(WindowSettings(config: config).copyKey.isEmpty)
  #expect(WindowSettings(config: config).pasteKey.isEmpty)
  let copy = "bind('cmd+k', 'terminal.copy')"
  try copy.write(to: config, atomically: true, encoding: .utf8)
  #expect(WindowSettings(config: config).copyKey == "k")
  #expect(WindowSettings(config: config).pasteKey.isEmpty)
  for other in ["bind('CMD+K','terminal.paste')", "bind('cmd+j','terminal.copy')"] {
    try (copy + "\n" + other).write(to: config, atomically: true, encoding: .utf8)
    #expect(WindowSettings(config: config).copyKey.isEmpty)
  }
}
