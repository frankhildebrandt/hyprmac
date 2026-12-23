import CoreGraphics
import Foundation
import Testing

@testable import HyprMacKit

@Test func noKeyboardShortcutIsReservedWithoutAnActiveLuaBinding() throws {
  let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
  defer { try? FileManager.default.removeItem(at: file) }
  var settings = Settings()
  #expect(settings.bindings.isEmpty)
  try "bind('cmd+ctrl+alt+right','desktop.reveal','toggle')".write(
    to: file, atomically: true, encoding: .utf8)
  try settings.reload(file)
  #expect(settings.bindings.count == 1)
  try FileManager.default.removeItem(at: file)
  try settings.reload(file)
  #expect(settings.bindings.isEmpty)
}

let defaultConfigURL = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
  .deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent(
    "Examples/config.lua")

@Test func distributedLuaBindsAllDirectionsAndKeepsTheDesktopShortcutSeparate() throws {
  var settings = Settings()
  try settings.reload(defaultConfigURL)
  for direction in ["left", "right", "up", "down"] {
    #expect(settings.bindings["ctrl+alt+" + direction] == ["window.focus", direction])
    #expect(
      settings.bindings["ctrl+alt+shift+" + direction] == ["window.swap", "focused", direction])
    #expect(
      settings.bindings["ctrl+cmd+" + direction] == [
        "window.resize_step", "focused", direction, "40",
      ])
    #expect(
      settings.bindings["ctrl+cmd+shift+" + direction] == [
        "window.move_monitor", "focused", direction,
      ])
  }
  #expect(settings.bindings["cmd+ctrl+alt+right"] == ["desktop.reveal", "toggle"])
}

@Test func maximizeUsesReturnOnlyWhenTheLuaBindingIsLoaded() throws {
  var settings = Settings()
  #expect(settings.bindings["ctrl+alt+return"] == nil)
  try settings.reload(defaultConfigURL)
  #expect(settings.bindings["ctrl+alt+return"] == ["window.maximize", "focused", "toggle"])
  #expect(try Shortcut("ctrl+alt+return").key == 36)
}

@Test func workspaceShortcutsComeOnlyFromTheLuaTemplate() throws {
  var settings = Settings()
  #expect(settings.bindings.isEmpty)
  try settings.reload(defaultConfigURL)
  #expect(settings.bindings["ctrl+alt+tab"] == ["workspace.next"])
  #expect(settings.bindings["ctrl+alt+shift+tab"] == ["workspace.previous"])
  #expect(settings.bindings["ctrl+alt+space"] == ["workspace.last"])
  #expect(try Shortcut("ctrl+alt+tab").key == 48)
}

@Test func theTemplateOpensTheGlobalSearchWithoutAnActiveExampleAction() throws {
  var settings = Settings()
  try settings.reload(defaultConfigURL)
  #expect(settings.bindings["ctrl+alt+cmd+p"] == ["launcher.show"])
  #expect(settings.actions.isEmpty)
}
