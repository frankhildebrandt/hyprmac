import Foundation
import Testing

@testable import HyprMacKit

struct WorkspaceAppTests {
  let wide = CGRect(x: 0, y: 0, width: 1200, height: 800)
  let tall = CGRect(x: 1200, y: 0, width: 800, height: 1200)
  var displays: [String: CGRect] { ["main": wide, "side": tall] }
  let native = ["main": "work", "side": "chat"]

  func connect(_ desktop: inout Desktop, rows: String = "a,b,c+d") throws {
    var settings = Settings()
    try settings.apply(["workspace", "6", "portrait", "dwindle", rows])
    desktop.connect(displays, primary: "main", native: native, rules: settings.workspaceRules)
  }

  func open(
    _ id: String, in desktop: inout Desktop, bundle: String? = nil, on display: String = "main"
  ) {
    desktop.discover(id, on: display, bundle: bundle ?? id, title: "", frame: wide, rules: [])
  }

  /// Save and read back, which also validates the stored layout.
  func restarted(_ desktop: Desktop) throws -> Desktop {
    let data = try Snapshot(desktop: desktop, session: "boot", minimized: []).data()
    return try Snapshot.read(data, session: "boot").desktop
  }

  @Test func onlyTheFirstWindowOfAListedAppGoesToTheBackgroundWorkspace() throws {
    var desktop = Desktop()
    try connect(&desktop)
    open("foreign", in: &desktop)
    open("first", in: &desktop, bundle: "a")
    #expect(desktop.current.focus == "foreign")
    open("second", in: &desktop, bundle: "a")
    #expect(desktop.owner(of: "first") == "6")
    #expect(desktop.owner(of: "foreign") == "1")
    #expect(desktop.owner(of: "second") == "1")
  }

  @Test func movingAWindowOutAndBackReclaimsItsPlaceWithoutPullingOtherWindows() throws {
    var desktop = Desktop()
    try connect(&desktop)
    open("first", in: &desktop, bundle: "a")
    open("other", in: &desktop, bundle: "a")
    try desktop.execute(["window.move", "first", "1"])
    try connect(&desktop)
    open("first", in: &desktop, bundle: "a")
    #expect(desktop.owner(of: "first") == "1")
    #expect(desktop.owner(of: "other") == "1")
    try desktop.execute(["window.move", "other", "6"])
    open("third", in: &desktop, bundle: "a")
    #expect(desktop.owner(of: "third") == "1")
  }

  @Test func aMonitorMoveCanFillAnAvailablePlace() throws {
    var desktop = Desktop()
    desktop.connect(displays, native: native)
    open("first", in: &desktop, bundle: "a")
    try connect(&desktop)
    try desktop.execute(["workspace.focus", "6"])
    #expect(desktop.owner(of: "first") == "1")
    try desktop.execute(["window.move_monitor", "first", "right"], frames: desktop.frames(gap: 0))
    #expect(desktop.owner(of: "first") == "6")
    open("second", in: &desktop, bundle: "a")
    #expect(desktop.owner(of: "second") == "1")
  }

  @Test func aRestoredPlaceIsTakenBeforeTheFirstWindowScanCompletes() throws {
    var desktop = Desktop()
    try connect(&desktop)
    open("first", in: &desktop, bundle: "a")
    desktop = try restarted(desktop)
    try connect(&desktop)
    open("second", in: &desktop, bundle: "a")
    open("first", in: &desktop, bundle: "a")
    #expect(desktop.owner(of: "first") == "6")
    #expect(desktop.owner(of: "second") == "1")
  }

  @Test func snapshotRejectsAppReferencesToAbsentWindows() throws {
    var desktop = Desktop()
    try connect(&desktop)
    open("first", in: &desktop, bundle: "a")
    let data = try Snapshot(desktop: desktop, session: "boot", minimized: []).data()
    var state = try RPC.decode(String(decoding: data, as: UTF8.self))
    var spaces = try #require(state["spaces"] as? [String: Object])
    let apps = try #require(spaces["6"]?["appBundles"] as? Object)
    spaces["6"]?["appBundles"] = ["gone": try #require(apps["first"])]
    state["spaces"] = spaces
    let invalid = Data(try RPC.encode(state).utf8)
    #expect(throws: CommandError.self) { try Snapshot.read(invalid, session: "boot") }
  }

  @Test func anOlderSessionCanRecognizeAnExistingPlaceWithoutMovingKnownWindows() throws {
    var desktop = Desktop()
    desktop.connect(displays, native: native)
    open("elsewhere", in: &desktop, bundle: "b")
    try desktop.execute(["workspace.focus", "2"])
    try desktop.execute(["workspace.focus", "6"])
    open("first", in: &desktop, bundle: "a", on: "side")
    desktop = try restarted(desktop)
    try connect(&desktop)
    let scan = desktop.orderedForDiscovery(["first", "elsewhere", "another"], by: \.self)
    for id in scan {
      open(
        id, in: &desktop, bundle: id == "elsewhere" ? "b" : "a", on: id == "first" ? "side" : "main"
      )
    }
    #expect(desktop.owner(of: "elsewhere") == "1")
    #expect(desktop.owner(of: "first") == "6")
    #expect(desktop.owner(of: "another") == "1")
  }
}
