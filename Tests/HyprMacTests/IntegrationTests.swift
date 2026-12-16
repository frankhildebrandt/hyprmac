import CoreGraphics
import Foundation
import Testing

@testable import HyprMacKit

@Test func movementUsesBezierTimeAndReachesExactEndpoints() {
  let a = CGRect(x: 0, y: 0, width: 400, height: 200)
  let b = CGRect(x: 200, y: 40, width: 600, height: 400)
  let animation = Animation()
  #expect(animation.frame(a, b, progress: 0) == a)
  #expect(animation.frame(a, b, progress: 0.5).minX == 160)
  #expect(animation.frame(a, b, progress: 1) == b)
  #expect(animation.duration(a, b) == 300)
  #expect(animation.duration(a, a.offsetBy(dx: 4, dy: 0)) == 180)
  #expect(animation.duration(a, CGRect(x: 0, y: 0, width: 600, height: 200)) == 250)
}

@Test func luaCanDisableMovesAndSetTheCurveAndMouseFocus() throws {
  let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
  defer { try? FileManager.default.removeItem(at: url) }
  try "option('move_ms',0) option('focus_mouse',true) bezier(0,0,1,1)".write(
    to: url, atomically: true, encoding: .utf8)
  var settings = Settings()
  try settings.reload(url)
  #expect(settings.animation.move == 0)
  #expect(settings.animation.curve == [0, 0, 1, 1])
  #expect(settings.focusMouse)
}

@Test func shortcutsNormalizeModifierOrderAndRejectPlainKeys() throws {
  #expect(try Shortcut("alt+ctrl+2") == Shortcut("ctrl+alt+2"))
  #expect(throws: CommandError.self) { try Shortcut("a") }
  #expect(throws: CommandError.self) { try Shortcut("cmd+cmd+a") }
}

@Test func shortcutsUseThePhysicalANSIKeyWithoutShiftingLaterLetters() throws {
  #expect(try Shortcut("ctrl+i").key == 34)
  #expect(try Shortcut("ctrl+m").key == 46)
}

@Test func stateFilePreservesInvalidDataBeforeTheNextAtomicSave() throws {
  let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
  try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
  defer { try? FileManager.default.removeItem(at: dir) }
  let url = dir.appendingPathComponent("state.json")
  try Data("invalid".utf8).write(to: url)
  let store = StateStore(url: url)
  #expect(try store.load() == nil)
  try store.save(Desktop(), minimized: [])
  #expect(try store.load() != nil)
  #expect(try FileManager.default.contentsOfDirectory(atPath: dir.path).count == 2)
}

@Test func pausedMenuOffersAnExplicitStartAndPermissionSettingsThroughCommands() throws {
  let menu = MenuActions.entries(desktop: Desktop(), enabled: false, trusted: false)
  #expect(menu.contains { $0.args == ["app.permissions"] })
  #expect(menu.contains { $0.args == ["desktop.enable", "true"] })
  for entry in menu { _ = try Command.parse(entry.args) }
}

@Test func runningMenuExposesTheFocusedWindowAndAvailableWorkspaces() throws {
  var d = Desktop()
  let area = CGRect(x: 0, y: 0, width: 900, height: 600)
  d.connect(["display": area])
  d.add("42", on: "display")
  let entries = MenuActions.entries(desktop: d, enabled: true, trusted: true)
  #expect(entries.contains { $0.args == ["window.set_floating", "42", "true"] })
  #expect(entries.contains { $0.args == ["workspace.focus", "2"] })
  for entry in entries { _ = try Command.parse(entry.args) }
}
