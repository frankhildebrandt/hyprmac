import CoreGraphics
import Testing

@testable import HyprMacKit

private let monitor = CGRect(x: 0, y: 0, width: 1200, height: 900)
private let screens = ["left": monitor, "right": monitor.offsetBy(dx: 1200, dy: 0)]
private let first = ["left": "work", "right": "chat"]
private let second = ["left": "mail", "right": "chat"]

@Test func changingOneMissionControlDesktopKeepsTheOtherDisplayAndRestoresItsLayout() throws {
  var d = Desktop()
  d.connect(screens, native: first)
  d.add("a", on: "left")
  d.add("b", on: "right")
  try d.execute(["layout.set", "master"])
  let original = d.frames(gap: 8)
  d.connect(screens, native: second)
  #expect(d.frames(gap: 8) == ["b": original["b"]!])
  #expect(d.current.layout == .dwindle)
  d.add("c", on: "left")
  d.connect(screens, native: first)
  #expect(d.current.focus == "a")
  #expect(d.current.layout == .master)
  #expect(d.frames(gap: 8) == original)
  d.connect(screens, native: second)
  #expect(d.current.focus == "c")
}

@Test func nativeDesktopsRememberTheChosenHyprMacWorkspaceAcrossRestarts() throws {
  var d = Desktop()
  d.connect(screens, native: first)
  d.add("a", on: "left")
  try d.execute(["workspace.focus", "editor"])
  d.add("code", on: "left")
  d.connect(screens, native: second)
  try d.execute(["workspace.focus", "inbox"])
  let bytes = try Snapshot(desktop: d, session: "boot", minimized: ["a"]).data()
  var restored = try Snapshot.read(bytes, session: "boot").desktop
  restored.connect(screens, native: first)
  #expect(restored.name == "editor")
  #expect(restored.current.focus == "code")
  try restored.execute(["workspace.focus", "1"])
  #expect(restored.current.focus == "a")
  restored.connect(screens, native: second)
  #expect(restored.name == "inbox")
}

@Test func anInactiveNativeDesktopCannotBeRevealedByHyprMacOrOfferedInTheMenu() throws {
  var d = Desktop()
  d.connect(screens, native: first)
  d.add("a", on: "left")
  d.connect(screens, native: second)
  d.add("b", on: "left")
  let original = d.frames(gap: 8)
  for args in [
    ["window.focus", "a"], ["workspace.focus", "1"],
    ["window.move", "b", "1"], ["window.move", "a", "2"],
  ] {
    #expect(throws: CommandError.self) { try d.execute(args) }
  }
  let menu = MenuActions.entries(desktop: d, enabled: true, trusted: true)
  #expect(!menu.contains { $0.args == ["workspace.focus", "1"] })
  #expect(d.frames(gap: 8) == original)
}

@Test func backgroundHyprMacWorkspacesStayBoundToTheScreenThatCreatedThem() throws {
  var d = Desktop()
  d.connect(screens, native: first)
  d.add("a", on: "left")
  try d.execute(["window.move", "a", "moved"])
  let rule = Rule(bundle: "app", workspace: "ruled")
  d.discover("b", on: "left", bundle: "app", title: "", frame: monitor, rules: [rule])
  d.connect(screens, native: second)
  #expect(!d.isAvailable("moved"))
  #expect(!d.isAvailable("ruled"))
  d.connect(screens, native: first)
  try d.execute(["workspace.focus", "2"])
  try d.execute(["workspace.focus", "ruled"])
  #expect(d.active == "left")
  #expect(d.current.focus == "b")
  #expect(d.visible["right"] == "2")
}

@Test func aRuleCannotSendANewWindowToAnInactiveNativeDesktop() throws {
  var d = Desktop()
  d.connect(screens, native: first)
  try d.execute(["workspace.focus", "editor"])
  d.connect(screens, native: second)
  let rule = Rule(bundle: "app", workspace: "editor", floating: true)
  let rect = monitor.insetBy(dx: 20, dy: 20)
  d.discover("a", on: "left", bundle: "app", title: "", frame: rect, rules: [rule])
  #expect(d.frames(gap: 8)["a"] == rect)
  #expect(d.owner(of: "a") == d.name)
}

@Test func anOldMonitorOnlySnapshotSeparatesOffscreenWindowsWithoutLosingTheirState() throws {
  var d = Desktop()
  d.connect(screens)
  for id in ["a", "b", "c"] { d.add(id, on: "left") }
  try d.execute(["window.set_floating", "c", "true"])
  let floating = d.current.floating["c"]
  let snapshot = try Snapshot(desktop: d, session: "boot", minimized: []).data()
  var restored = try Snapshot.read(snapshot, session: "boot").desktop
  restored.connect(screens, native: first)
  let inactive = NativeDesktop(display: "left", uuid: "mail")
  for id in ["b", "c"] { restored.assign(id, to: inactive, in: monitor) }
  #expect(restored.frames(gap: 0) == ["a": monitor])
  restored.connect(screens, native: second)
  #expect(restored.current.floating["c"] == floating)
  #expect(restored.frames(gap: 0)["b"] == monitor)
  #expect(restored.visible["right"] == "2")
}

@Test func nativeWorkspacePreferencesSurviveANewBootWithoutReusingOldWindowIDs() throws {
  var d = Desktop()
  d.connect(screens, native: first)
  try d.execute(["layout.set", "master"])
  try d.execute(["layout.ratio", "0.61"])
  d.add("old", on: "left")
  d.connect(screens, native: second)
  let data = try Snapshot(desktop: d, session: "boot", minimized: []).data()
  var restored = try Snapshot.read(data, session: "new").desktop
  restored.connect(screens, native: first)
  #expect(restored.current.layout == .master)
  #expect(restored.current.masterRatio == 0.61)
  #expect(restored.owner(of: "old") == nil)
}

@Test func twoFrontWorkspacesOnTheSameNativeDesktopCannotBeRestored() throws {
  var d = Desktop()
  d.connect(screens, native: first)
  d.spaces["conflict"] = d.current
  let data = try Snapshot(desktop: d, session: "boot", minimized: []).data()
  #expect(throws: CommandError.self) { try Snapshot.read(data, session: "boot") }
}

@Test func discoveringAWindowOnAnotherNativeDesktopLeavesVisibleFocusAndSplitsAlone() {
  var d = Desktop()
  d.connect(screens, native: first)
  d.add("a", on: "left")
  let background = NativeDesktop(display: "left", uuid: "mail")
  d.discover(
    "mail", on: "left", bundle: "app", title: "", frame: monitor, rules: [], native: background)
  #expect(d.frames(gap: 0) == ["a": monitor])
  #expect(d.current.focus == "a")
  d.connect(screens, native: second)
  #expect(d.frames(gap: 0) == ["mail": monitor])
}
