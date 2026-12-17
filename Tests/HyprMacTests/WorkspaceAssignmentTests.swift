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
}
