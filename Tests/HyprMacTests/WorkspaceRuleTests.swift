import Foundation
import Testing

@testable import HyprMacKit

struct WorkspaceRuleTests {
  let wide = CGRect(x: 0, y: 0, width: 1400, height: 900)
  let tall = CGRect(x: 1400, y: 0, width: 800, height: 1200)
  let side = "BC0EF605-4C8A-42FD-868E-79D12BE53356"
  var displays: [String: CGRect] { ["main-id": wide, side: tall] }
  var native: [String: String] { ["main-id": "work", side: "chat"] }

  @Test func rulesReserveNumericNamesAndCreateUnselectedWorkspacesOnTheirOwnDisplay() throws {
    var d = Desktop()
    let rules = [
      "1": try WorkspaceRule(monitor: "portrait", layout: .master),
      "web": try WorkspaceRule(monitor: "main"),
      "chat": try WorkspaceRule(monitor: side),
    ]
    d.connect(displays, primary: "main-id", native: native, rules: rules)
    #expect(!d.visible.values.contains("1"))
    try d.execute(["workspace.focus", "1"])
    #expect(d.active == side)
    #expect(d.current.layout == .master)
    try d.execute(["workspace.focus", "web"])
    #expect(d.active == "main-id")
    try d.execute(["workspace.focus", "chat"])
    #expect(d.active == side)
  }

  @Test func visibleMoveRestoresTheSourceAndKeepsTheDisplacedWorkspaceInLocalHistory() throws {
    var d = Desktop()
    d.connect(displays, native: native)
    d.add("source", on: "main-id")
    d.add("other", on: side)
    try d.execute(["workspace.focus", "editor"])
    d.add("code", on: "main-id")
    try d.execute(["layout.set", "master"])
    try d.execute(["layout.ratio", "0.66"])
    let rules = ["editor": try WorkspaceRule(monitor: "portrait")]
    d.connect(displays, primary: "main-id", native: native, rules: rules)
    #expect(d.frames(gap: 0) == ["source": wide, "code": tall])
    #expect(d.active == side)
    #expect(d.name == "editor")
    #expect(d.current.layout == .master)
    #expect(d.current.masterRatio == 0.66)
    try d.execute(["workspace.last"])
    #expect(d.frames(gap: 0) == ["source": wide, "other": tall])
    try d.execute(["workspace.last"])
    #expect(d.name == "editor")
  }

  @Test func aRuleWaitsForTheSourceDesktopToReturnWithoutSwitchingMissionControl() throws {
    var d = Desktop()
    d.connect(displays, native: native)
    try d.execute(["workspace.focus", "work"])
    d.add("app", on: "main-id")
    let rules = ["work": try WorkspaceRule(monitor: side)]
    let other = ["main-id": "mail", side: "chat"]
    d.connect(displays, primary: "main-id", native: other, rules: rules)
    #expect(!d.isAvailable("work"))
    #expect(d.visibility(of: "work", minimized: false, owned: false) == .leave)
    #expect(d.spaces["work"]?.location?.selected == true)
    d.connect(displays, primary: "main-id", native: native, rules: rules)
    #expect(d.frames(gap: 0)["app"] == tall)
  }

  @Test(arguments: ["portrait", "bc0ef605-4c8a-42fd-868e-79d12be53356"])
  func fallbackAndReturnCarryTheSameWorkspaceAcrossASavedSession(_ selector: String) throws {
    var d = Desktop()
    let rules = ["chat": try WorkspaceRule(monitor: selector, layout: .master)]
    d.connect(displays, primary: "main-id", native: native, rules: rules)
    try d.execute(["workspace.focus", "chat"])
    d.add("message", on: side)
    try d.execute(["layout.set", "dwindle"])
    d.connect(["main-id": wide], primary: "main-id", native: ["main-id": "work"], rules: rules)
    #expect(d.frames(gap: 0) == ["message": wide])
    #expect(d.name == "chat")
    let data = try Snapshot(desktop: d, session: "one", minimized: []).data()
    d = try Snapshot.read(data, session: "one").desktop
    d.connect(displays, primary: "main-id", native: native, rules: rules)
    #expect(d.frames(gap: 0) == ["message": tall])
    #expect(d.name == "chat")
    #expect(d.current.layout == .dwindle)
    #expect(d.visible["main-id"] == "1")
    try d.execute(["workspace.last"])
    #expect(d.name == "2")
  }

  @Test func aFullScreenTargetDefersPlacementInsteadOfBorrowingTheMainDesktop() throws {
    var d = Desktop()
    let rules = ["chat": try WorkspaceRule(monitor: "portrait")]
    d.connect(displays, primary: "main-id", native: ["main-id": "work"], rules: rules)
    #expect(throws: CommandError.self) { try d.execute(["workspace.focus", "chat"]) }
    let app = Rule(bundle: "app", workspace: "chat")
    d.discover("message", on: "main-id", bundle: "app", title: "", frame: wide, rules: [app])
    #expect(d.owner(of: "message") == "1")
    d.connect(displays, primary: "main-id", native: native, rules: rules)
    try d.execute(["workspace.focus", "chat"])
    #expect(d.active == side)
    #expect(d.frames(gap: 0) == ["message": wide])
  }

  @Test func exchangingTwoVisibleWorkspacesKeepsBothVisibleWithoutCreatingAnotherWorkspace() throws
  {
    var d = Desktop()
    d.connect(displays, native: native)
    d.add("a", on: "main-id")
    d.add("b", on: side)
    let rules = [
      "1": try WorkspaceRule(monitor: side), "2": try WorkspaceRule(monitor: "main"),
    ]
    d.connect(displays, primary: "main-id", native: native, rules: rules)
    #expect(d.frames(gap: 0) == ["a": tall, "b": wide])
    #expect(d.spaces.count == 2)
    #expect(d.active == side)
    let data = try Snapshot(desktop: d, session: "one", minimized: []).data()
    var restored = try Snapshot.read(data, session: "one").desktop
    restored.connect(displays, primary: "main-id", native: native, rules: rules)
    #expect(restored.visible == d.visible)
    #expect(restored.spaces == d.spaces)
  }

  @Test func movingABackgroundWorkspaceKeepsBothDisplaysAndClearsItsOldHistory() throws {
    var d = Desktop()
    d.connect(displays, native: native)
    try d.execute(["workspace.focus", "mail"])
    d.add("message", on: "main-id")
    try d.execute(["workspace.last"])
    let visible = d.visible
    d.connect(
      displays, primary: "main-id", native: native,
      rules: [
        "mail": try WorkspaceRule(monitor: side)
      ])
    #expect(d.visible == visible)
    #expect(d.spaces["mail"]?.location?.screen.display == side)
    #expect(d.visibility(of: "mail", minimized: true, owned: true) == .leave)
    d.connect(
      displays, primary: "main-id", native: native,
      rules: [
        "mail": try WorkspaceRule(monitor: "main")
      ])
    try d.execute(["workspace.last"])
    #expect(d.visible == visible)
  }

  @Test(arguments: [true, false])
  func insertingIntoARuledWorkspaceUsesTheTargetOrientation(_ viaAppRule: Bool) throws {
    var d = Desktop()
    let rules = ["chat": try WorkspaceRule(monitor: "portrait")]
    d.connect(displays, primary: "main-id", native: native, rules: rules)
    for id in ["a", "b"] {
      if viaAppRule {
        let rule = Rule(bundle: "app", workspace: "chat")
        d.discover(id, on: "main-id", bundle: "app", title: "", frame: wide, rules: [rule])
      } else {
        d.add(id, on: "main-id")
        try d.execute(["window.move", id, "chat"])
      }
    }
    try d.execute(["workspace.focus", "chat"])
    let frames = d.frames(gap: 0)
    #expect(frames["a"]?.width == tall.width)
    #expect(frames["b"]?.minY == tall.midY)
  }

  @Test func aFloatingWindowKeepsItsLocalOffsetAcrossMonitors() throws {
    var d = Desktop()
    d.connect(displays, native: native)
    let rect = CGRect(x: 130, y: 80, width: 280, height: 190)
    let app = Rule(bundle: "app", floating: true)
    d.discover("tool", on: "main-id", bundle: "app", title: "", frame: rect, rules: [app])
    let rules = ["1": try WorkspaceRule(monitor: side)]
    d.connect(displays, primary: "main-id", native: native, rules: rules)
    #expect(d.frames(gap: 0)["tool"] == rect.offsetBy(dx: tall.minX, dy: 0))
    d.connect(["main-id": wide], primary: "main-id", native: ["main-id": "work"], rules: rules)
    #expect(d.frames(gap: 0)["tool"] == rect)
  }
}
