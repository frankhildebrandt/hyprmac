import CoreGraphics
import Testing

@testable import HyprMacKit

struct NativeDesktopTests {
  let monitor = CGRect(x: 0, y: 0, width: 1200, height: 900)
  var screens: [String: CGRect] { ["left": monitor, "right": monitor.offsetBy(dx: 1200, dy: 0)] }
  let first = ["left": "work", "right": "chat"]
  let second = ["left": "mail", "right": "chat"]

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

  @Test func inactiveMacOSDesktopsNeverTriggerDockOperations() throws {
    var d = Desktop()
    d.connect(screens, native: first)
    d.add("a", on: "left")
    d.connect(screens, native: second)
    #expect(d.visibility(of: "1", minimized: false, owned: false) == .leave)
    #expect(d.visibility(of: "1", minimized: true, owned: true) == .leave)
    d.connect(screens, native: first)
    #expect(d.visibility(of: "1", minimized: true, owned: true) == .restore)
    try d.execute(["workspace.focus", "other"])
    #expect(d.visibility(of: "1", minimized: false, owned: false) == .minimize)
  }

  @Test func aNativeSwitchInvalidatesOnlyPendingTargetsOnTheDepartingDisplay() {
    var d = Desktop()
    d.connect(screens, native: first)
    d.add("a", on: "left")
    d.add("b", on: "right")
    let previous = d
    d.connect(screens, native: second)
    #expect(d.departingWindows(from: previous) == ["a"])
    let unchanged = d
    d.connect(screens, native: second)
    #expect(d.departingWindows(from: unchanged).isEmpty)
  }

  @Test func anUnconfirmedNativeDesktopMustNotBeUsedForTheNextLayout() {
    var d = Desktop()
    d.connect(screens, native: first)
    d.add("a", on: "left")
    d.add("b", on: "right")
    d.connect(screens, native: ["right": "chat"])
    #expect(d.frames(gap: 0) == ["b": screens["right"]!])
    #expect(d.visibility(of: "1", minimized: false, owned: false) == .leave)
    d.connect(screens, native: first)
    #expect(d.frames(gap: 0)["a"] == monitor)
  }
}
