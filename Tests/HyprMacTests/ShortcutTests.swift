import CoreGraphics
import Foundation
import Testing

@testable import HyprMacKit

@Test func noKeyboardShortcutIsReservedWithoutAnActiveLuaBinding() throws {
  #expect(Settings().bindings.isEmpty)
  let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
  #expect(try Settings.read(file).bindings.isEmpty)
}

let defaultConfigURL = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
  .deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent(
    "Examples/config.lua")

@Test func distributedLuaBindsAllDirectionsAndKeepsTheDesktopShortcutSeparate() throws {
  let settings = try Settings.read(defaultConfigURL)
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

@Test func theTemplateMaximizesWithReturn() throws {
  let settings = try Settings.read(defaultConfigURL)
  #expect(settings.bindings["ctrl+alt+return"] == ["window.maximize", "focused", "toggle"])
  #expect(try Shortcut("ctrl+alt+return").key == 36)
}

@Test func theTemplateSwitchesWorkspaces() throws {
  let settings = try Settings.read(defaultConfigURL)
  #expect(settings.bindings["ctrl+alt+tab"] == ["workspace.next"])
  #expect(settings.bindings["ctrl+alt+shift+tab"] == ["workspace.previous"])
  #expect(settings.bindings["ctrl+alt+space"] == ["workspace.last"])
  #expect(try Shortcut("ctrl+alt+tab").key == 48)
}

@Test func theTemplateOpensTheGlobalSearchWithoutAnActiveExampleAction() throws {
  let settings = try Settings.read(defaultConfigURL)
  #expect(settings.bindings["ctrl+alt+cmd+p"] == ["launcher.show"])
  #expect(settings.actions.isEmpty)
}
