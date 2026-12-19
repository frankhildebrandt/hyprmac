import Foundation
import TerminalWindow
import Testing

extension BackgroundSettingsTests {
  @Test func aCheckoutCannotRunCodeOrOverrideTheCloseKey() throws {
    let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    try FileManager.default.createDirectory(at: root, withIntermediateDirectories: false)
    defer { try? FileManager.default.removeItem(at: root) }
    let file = root.appending(path: ".hyprterm.lua")
    let marker = root.appending(path: "unexpected")
    let config = try settings("option('background_opacity', 0.8)")
    let base = config.background(in: nil)
    for invalid in [
      "tool('stats', {program='btop'})",
      "bind('cmd+b', 'app.open_terminal_tool', 'stats')",
      "bind('cmd+q', 'app.close_terminal')",
      "bind('cmd+c', 'terminal.copy')",
      "bind('cmd+v', 'terminal.paste')",
      "option('language', 'es')",
      "option('link_target', 'window:Private')",
      "option('background_shader', '/tmp/other.metal')",
      "option('background_opacity', 0.1)",
      "option('background_shader_opacity', 1.1)",
      "assert(io.open('\(marker.path)', 'w')):close()",
      String(repeating: "-", count: 16_384),
    ] {
      try "option('background_opacity', 0.5)\n\(invalid)".write(
        to: file, atomically: true, encoding: .utf8)
      #expect(config.background(in: root) == base)
    }
    #expect(config.closeKey == "w")
    #expect(!FileManager.default.fileExists(atPath: marker.path))
  }

  @Test func linkedAndNonRegularProjectFilesAreIgnored() throws {
    let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    try FileManager.default.createDirectory(at: root, withIntermediateDirectories: false)
    defer { try? FileManager.default.removeItem(at: root) }
    let file = root.appending(path: ".hyprterm.lua")
    let linked = root.appending(path: "other.lua")
    let config = try settings("option('background_opacity', 0.8)")
    try "option('background_opacity', 0)".write(to: linked, atomically: true, encoding: .utf8)
    try FileManager.default.createSymbolicLink(at: file, withDestinationURL: linked)
    #expect(config.background(in: root).opacity == 0.8)
    try FileManager.default.removeItem(at: file)
    try FileManager.default.createDirectory(at: file, withIntermediateDirectories: false)
    #expect(config.background(in: root).opacity == 0.8)
  }
}
