import Foundation
import Testing

@testable import HyprMacKit

extension WorkspaceAppTests {
  @Test(arguments: [["main": "work", "side": "elsewhere"], ["main": "work"]])
  func anUnavailablePlaceLeavesTheFloatingRuleInEffect(_ screens: [String: String]) throws {
    var settings = Settings()
    try settings.apply(["workspace", "6", "portrait", "dwindle", "a,b"])
    try settings.apply(["rule", "a", "", "true"])
    var desktop = Desktop()
    try connect(&desktop, rows: "a,b")
    desktop.connect(displays, primary: "main", native: screens, rules: settings.workspaceRules)
    desktop.discover("a", on: "main", bundle: "a", title: "", frame: wide, rules: settings.rules)
    #expect(desktop.current.floating["a"] == wide)
  }

  @Test func aTemporarilyUnreadableOrInactiveSourceDoesNotSurrenderItsWindow() throws {
    var desktop = Desktop()
    try connect(&desktop)
    try desktop.execute(["workspace.focus", "6"])
    open("21-5-8", in: &desktop, bundle: "a", on: "side")
    let unreadable = desktop.resolveMissingWindows(seen: [], running: [21: 5], unreadable: [21])
    #expect(unreadable.isEmpty)
    let background = NativeDesktop(display: "main", uuid: "mail")
    desktop.discover(
      "b", on: "main", bundle: "b", title: "", frame: wide, rules: [], native: background)
    #expect(desktop.frames(gap: 0) == ["21-5-8": tall])
    #expect(desktop.current.focus == "21-5-8")
    let missing = desktop.resolveMissingWindows(seen: ["b"], running: [:], unreadable: [])
    #expect(missing == ["21-5-8"])
    for id in missing { desktop.current.remove(id) }
    open("22-6-9", in: &desktop, bundle: "a")
    #expect(desktop.frames(gap: 0) == ["22-6-9": tall])
    #expect(desktop.owner(of: "b") != "6")
  }

  @Test func explicitFloatingSurvivesRediscoveryAndRetilingReclaimsAnEmptyPlace() throws {
    var desktop = Desktop()
    try connect(&desktop)
    try desktop.execute(["workspace.focus", "6"])
    for id in ["a", "b", "c", "d"] { open(id, in: &desktop) }
    let before = desktop.frames(gap: 12)
    try desktop.execute(["window.set_floating", "c", "true"])
    try connect(&desktop)
    open("c", in: &desktop)
    let floating = desktop.frames(gap: 12)
    #expect(floating["d"]?.width == 776)
    #expect(!desktop.activeTiles(in: floating).contains("c"))
    #expect(floating["c"] == tall.insetBy(dx: 120, dy: 180))
    try desktop.execute(["window.set_floating", "c", "false"])
    #expect(desktop.frames(gap: 12) == before)
    #expect(desktop.current.focus == "c")
  }

  @Test(arguments: [["main": "work", "side": "elsewhere"], ["main": "work"]])
  func anInactiveOrFullScreenDestinationCannotCaptureNewWindows(_ screens: [String: String])
    throws
  {
    var settings = Settings()
    try settings.apply(["workspace", "6", "portrait", "dwindle", "a,b"])
    var desktop = Desktop()
    try connect(&desktop, rows: "a,b")
    try desktop.execute(["workspace.focus", "6"])
    open("21-5-8", in: &desktop, bundle: "a", on: "side")
    desktop.connect(displays, primary: "main", native: screens, rules: settings.workspaceRules)
    open("b", in: &desktop)
    #expect(desktop.owner(of: "b") == "1")
    #expect(desktop.frames(gap: 0) == ["b": wide])
    #expect(desktop.visibility(of: "6", minimized: true, owned: true) == .leave)
    #expect(throws: CommandError.self) { try desktop.execute(["workspace.focus", "6"]) }
    let missing = desktop.resolveMissingWindows(seen: ["b"], running: [21: 5], unreadable: [])
    #expect(missing.isEmpty)
    try connect(&desktop, rows: "a,b")
    open("b", in: &desktop)
    #expect(desktop.frames(gap: 0) == ["b": wide, "21-5-8": tall])
    #expect(desktop.spaces["6"]?.focus == "21-5-8")
  }

  @Test(arguments: [true, false])
  func temporarilyMissingTilesKeepTheirClaimUntilTheyReallyClose(_ hidden: Bool) throws {
    var desktop = Desktop()
    try connect(&desktop)
    try desktop.execute(["workspace.focus", "6"])
    open("a", in: &desktop)
    open("b", in: &desktop)
    open("extra", in: &desktop, bundle: "a", on: "side")
    let before = desktop.frames(gap: 0)
    if hidden { desktop.hidden = ["a"] }
    let frames = desktop.frames(gap: 0, excluding: hidden ? [] : ["a"])
    #expect(frames["a"] == nil)
    #expect(frames["b"] == CGRect(x: 1200, y: 0, width: 800, height: 600))
    #expect(frames["extra"] == CGRect(x: 1200, y: 600, width: 800, height: 600))
    #expect(desktop.activeTiles(in: frames) == ["b", "extra"])
    desktop.hidden = []
    #expect(desktop.frames(gap: 0) == before)
    desktop.current.remove("a")
    #expect(desktop.frames(gap: 0)["extra"] == CGRect(x: 1200, y: 0, width: 800, height: 600))
  }
}
