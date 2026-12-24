import CoreGraphics
import HyprConfig
import Testing

@testable import HyprMacKit

private func desktop() throws -> Desktop {
  var desktop = Desktop()
  desktop.connect(["main": CGRect(x: 0, y: 0, width: 1400, height: 1000)])
  desktop.add("1-2-3", on: "main")
  try desktop.execute(["workspace.focus", "code"])
  try desktop.execute(["workspace.focus", "1"])
  return desktop
}

private func entries(_ settings: Settings) throws -> [LauncherEntry] {
  let desktop = try desktop()
  return LauncherEntry.commands(
    menu: MenuActions.entries(desktop: desktop, enabled: true, trusted: true), settings: settings,
    focus: desktop.current.focus)
}

@Test func aNamedActionShowsItsShortcut() throws {
  var settings = Settings()
  settings.actions = [NamedAction(name: "Tidy", steps: [["layout.set", "master"]])]
  settings.bindings = ["ctrl+alt+shift+x": ["action.run", "Tidy"]]
  let found = try entries(settings).filter { $0.title == "Tidy" }
  #expect(found.map(\.kind) == [.action])
  #expect(found.first?.steps == [["action.run", "Tidy"]])
  #expect(found.first?.detail == "⌃⌥⇧X")
}

@Test func aShortcutJoinsTheMenuEntryOfTheSameCommand() throws {
  var settings = Settings()
  settings.bindings = [
    "cmd+ctrl+m": ["layout.set", "master"], "ctrl+alt+2": ["workspace.focus", "code"],
    "ctrl+alt+return": ["window.maximize", "focused", "toggle"],
  ]
  let found = try entries(settings)
  #expect(found.filter { $0.steps == [["layout.set", "master"]] }.map(\.detail) == ["⌃⌘M"])
  let code = try #require(found.first { $0.steps == [["workspace.focus", "code"]] })
  #expect(code.kind == .workspace && code.detail == "⌃⌥2")
  let maximize = found.filter { $0.steps.first?.first == "window.maximize" }
  #expect(maximize.map(\.title) == ["Maximize Window"])
  #expect(maximize.map(\.detail) == ["⌃⌥↩"])
}

@Test func otherLuaShortcutsAppearWithTheirCommandAndDescription() throws {
  var settings = Settings()
  settings.bindings = [
    "ctrl+alt+left": ["window.focus", "left"], "ctrl+alt+cmd+p": ["launcher.show"],
  ]
  let found = try entries(settings).filter { $0.kind == .shortcut }
  #expect(found.map(\.title) == ["window.focus left"])
  #expect(found.first?.subtitle == "Focus by window ID, next, left, right, up or down")
  #expect(found.first?.detail == "⌃⌥←")
}

@Test func theSearchDoesNotOfferToOpenItself() throws {
  #expect(try !entries(Settings()).contains { $0.steps == [["launcher.show"]] })
  #expect(
    MenuActions.entries(desktop: Desktop(), enabled: false, trusted: true)
      .contains { $0.args == ["launcher.show"] })
}

@Test func theSameCommandAppearsOnce() throws {
  var settings = Settings()
  settings.bindings = [
    "ctrl+alt+a": ["window.focus", "left"], "ctrl+alt+b": ["window.focus", "left"],
  ]
  let found = try entries(settings)
  #expect(Set(found.map(\.id)).count == found.count)
}

@Test func theFrontWindowMovesToTheEndSoReturnSwitchesBack() {
  let numbers: [CGWindowID] = [10, 20, 30, 40]
  #expect(numbers.byRecency(front: [30, 99, 10, 40], number: { $0 }) == [10, 40, 20, 30])
  #expect(numbers.byRecency(front: [], number: { $0 }) == numbers)
}
