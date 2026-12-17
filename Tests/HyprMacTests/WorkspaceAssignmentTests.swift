import Foundation
import Testing

@testable import HyprMacKit

extension WorkspaceRuleTests {
  @Test func staleMembershipCannotUndoARuleMoveButALaterManualMoveWorks() throws {
    var d = Desktop()
    d.connect(displays, native: native)
    d.add("a", on: "main-id")
    let original = NativeDesktop(display: "main-id", uuid: "work")
    let target = NativeDesktop(display: side, uuid: "chat")
    let rules = ["1": try WorkspaceRule(monitor: side)]
    d.connect(displays, primary: "main-id", native: native, rules: rules)
    d.assign("a", to: original, in: wide)
    #expect(d.frames(gap: 0) == ["a": tall])
    d.assign("a", to: target, in: tall)
    d.assign("a", to: original, in: wide)
    #expect(d.frames(gap: 0) == ["a": wide])
  }

  @Test(arguments: [true, false])
  func aMinimizedWindowStaysInItsRuledDestinationBeforeAXCanMoveIt(_ viaRule: Bool) throws {
    var d = Desktop()
    let rules = ["chat": try WorkspaceRule(monitor: side)]
    d.connect(displays, primary: "main-id", native: native, rules: rules)
    let app = Rule(bundle: "app", workspace: viaRule ? "chat" : nil)
    let screen = NativeDesktop(display: "main-id", uuid: "work")
    d.discover(
      "a", on: "main-id", bundle: "app", title: "", frame: wide, rules: [app], native: screen)
    if !viaRule { try d.execute(["window.move", "a", "chat"]) }
    d.assign("a", to: screen, in: wide)
    #expect(d.owner(of: "a") == "chat")
    try d.execute(["workspace.focus", "chat"])
    #expect(d.frames(gap: 0) == ["a": tall])
  }

  @Test func aDeferredMoveSurvivesOnlyWithinTheSameBootSession() throws {
    var d = Desktop()
    let rules = ["chat": try WorkspaceRule(monitor: side)]
    d.connect(displays, primary: "main-id", native: native, rules: rules)
    d.add("message", on: "main-id")
    try d.execute(["window.move", "message", "chat"])
    let data = try Snapshot(desktop: d, session: "one", minimized: []).data()
    var restored = try Snapshot.read(data, session: "one").desktop
    restored.connect(displays, primary: "main-id", native: native, rules: rules)
    let original = NativeDesktop(display: "main-id", uuid: "work")
    restored.assign("message", to: original, in: wide)
    #expect(restored.owner(of: "message") == "chat")
    var rebooted = try Snapshot.read(data, session: "two").desktop
    rebooted.connect(displays, primary: "main-id", native: native, rules: rules)
    rebooted.add("message", on: side)
    rebooted.assign("message", to: original, in: wide)
    #expect(rebooted.owner(of: "message") == rebooted.visible["main-id"])
  }

  @Test func simultaneousFallbackKeepsThePreviouslyFocusedWorkspaceOnTop() throws {
    let extra = "99CF662B-945F-4369-9EF5-BFDBB911DA1F"
    var panels = displays
    panels[extra] = wide.offsetBy(dx: 2200, dy: 0)
    var desktops = native
    desktops[extra] = "third"
    var d = Desktop()
    d.connect(panels, native: desktops)
    d.add("chat", on: side)
    d.add("web", on: extra)
    try d.execute(["window.focus", "web"])
    let rules = [
      "2": try WorkspaceRule(monitor: side), "3": try WorkspaceRule(monitor: extra),
    ]
    d.connect(["main-id": wide], primary: "main-id", native: ["main-id": "work"], rules: rules)
    #expect(d.frames(gap: 0) == ["web": wide])
    #expect(d.workspaceNavigationStatus(excluding: [])["last"] == "1")
    try d.execute(["workspace.focus", "2"])
    #expect(d.frames(gap: 0) == ["chat": wide])
  }

  @Test func switchingTheDestinationDesktopWhileMinimizedKeepsTheDeferredAssignment() throws {
    var d = Desktop()
    let rules = ["chat": try WorkspaceRule(monitor: side)]
    d.connect(displays, primary: "main-id", native: native, rules: rules)
    d.add("message", on: "main-id")
    try d.execute(["window.move", "message", "chat"])
    d.connect(
      displays, primary: "main-id", native: ["main-id": "work", side: "elsewhere"], rules: rules)
    d.assign("message", to: NativeDesktop(display: "main-id", uuid: "work"), in: wide)
    #expect(d.owner(of: "message") == "chat")
    #expect(d.frames(gap: 0).isEmpty)
    d.connect(displays, primary: "main-id", native: native, rules: rules)
    try d.execute(["workspace.focus", "chat"])
    #expect(d.frames(gap: 0) == ["message": tall])
  }

  @Test func anOmittedWindowAwaitingRelocationStaysBoundWhileItsSourceIsInactive() throws {
    var d = Desktop()
    let rules = ["chat": try WorkspaceRule(monitor: side)]
    d.connect(displays, primary: "main-id", native: native, rules: rules)
    d.add("42-8-100", on: "main-id")
    try d.execute(["window.move", "42-8-100", "chat"])
    d.connect(
      displays, primary: "main-id", native: ["main-id": "elsewhere", side: "chat"], rules: rules)
    let original = NativeDesktop(display: "main-id", uuid: "work")
    let missing = d.resolveMissingWindows(seen: [], running: [42: 8], unreadable: []) { _, _ in
      original
    }
    #expect(missing.isEmpty)
    #expect(d.owner(of: "42-8-100") == "chat")
    d.connect(displays, primary: "main-id", native: native, rules: rules)
    try d.execute(["workspace.focus", "chat"])
    #expect(d.frames(gap: 0) == ["42-8-100": tall])
  }

  @Test func anAmbiguousPortraitSelectorFallsBackUntilOnlyOneTallDisplayRemains() throws {
    var d = Desktop()
    let rules = ["chat": try WorkspaceRule(monitor: "portrait")]
    var panels = displays
    panels["extra"] = tall.offsetBy(dx: 800, dy: 0)
    var desktops = native
    desktops["extra"] = "three"
    d.connect(panels, primary: "main-id", native: desktops, rules: rules)
    try d.execute(["workspace.focus", "chat"])
    #expect(d.active == "main-id")
    d.connect(displays, primary: "main-id", native: native, rules: rules)
    #expect(d.active == side)
    #expect(d.name == "chat")
  }
}
