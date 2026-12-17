import CoreGraphics
import Testing

@testable import HyprMacKit

private let area = CGRect(x: 0, y: 0, width: 1440, height: 900)

@Test func aMissingDisplayUUIDRejectsTheEntireScanBeforeQueryingSpaces() {
  let scan = DisplaySnapshot([("internal", area), (nil, area)]) { _ in
    Issue.record("The scan must have a stable ID for every screen")
    return nil
  }
  #expect(scan == nil)
}

private func reading(_ name: String = "internal", extra: String? = nil) throws -> DisplaySnapshot {
  let displays = [name, extra].compactMap { $0 }
  let rows: [Object] = displays.enumerated().map { index, display in
    let space: Object = ["ManagedSpaceID": index + 1, "type": 0, "uuid": "\(display)-space"]
    return ["Display Identifier": display, "Current Space": space, "Spaces": [space]]
  }
  return try #require(
    DisplaySnapshot(displays.map { ($0, area) }) { MissionControl(rows, displays: $0) })
}

@Test func reloadingRulesInvalidatesBothOldTargetsAndRetainsOtherAssignments() throws {
  let external = "6981B4D4-97A6-433A-BED6-B0D08FDDF971"
  let snapshot = try reading("panel", extra: external)
  var d = Desktop()
  d.connect(snapshot.areas, native: snapshot.spaces.current)
  let moving = try #require(d.visible["panel"])
  d.add("source", on: "panel")
  d.add("destination", on: external)
  let rules = [moving: try WorkspaceRule(monitor: external)]
  #expect(d.updateDisplays(snapshot, rules: rules) == ["source", "destination"])
  #expect(d.visible[external] == moving)
  #expect(d.updateDisplays(snapshot, rules: rules).isEmpty)
  #expect(d.updateDisplays(snapshot, rules: [:]).isEmpty)
  #expect(d.visible[external] == moving)
}

@Test func ruleStatusDistinguishesTheActualDisplayFromAMissingOrPendingTarget() throws {
  let external = "6981B4D4-97A6-433A-BED6-B0D08FDDF971"
  let panel = try reading("panel")
  let docked = try reading("panel", extra: external)
  let rules = ["chat": try WorkspaceRule(monitor: external, layout: .master)]
  var d = Desktop()
  _ = d.updateDisplays(panel, rules: rules)
  let fallback = try #require(d.workspaceRuleStatus(rules, snapshot: panel)["chat"])
  #expect(fallback["monitor"] as? String == external)
  #expect(fallback["initialLayout"] as? String == "master")
  #expect(fallback["display"] as? String == "panel")
  #expect(fallback["targetDisplay"] as? String == "panel")
  #expect(fallback["fallback"] as? Bool == true)
  #expect(fallback["pending"] as? Bool == false)
  let pending = try #require(d.workspaceRuleStatus(rules, snapshot: docked)["chat"])
  #expect(pending["display"] as? String == "panel")
  #expect(pending["targetDisplay"] as? String == external)
  #expect(pending["fallback"] as? Bool == false)
  #expect(pending["pending"] as? Bool == true)
  #expect(d.workspaceRuleStatus(rules, snapshot: nil)["chat"]?["pending"] as? Bool == true)
}

@Test func anInterruptedMonitorChangeRequiresTwoMatchingReadingsBeforeReflow() throws {
  let initial = try reading("internal", extra: "external")
  let disconnected = try reading()
  let now = ContinuousClock.now
  var monitor = DisplayRecovery()
  #expect(monitor.accept(initial, at: now) == true)
  #expect(monitor.accept(disconnected, at: now) == false)
  #expect(monitor.accept(disconnected, at: now + .milliseconds(50)) == false)
  #expect(monitor.accept(nil, at: now + .seconds(1)) == false)
  #expect(monitor.accept(disconnected, at: now + .seconds(2)) == false)
  #expect(monitor.confirmed == initial)
  #expect(monitor.accept(disconnected, at: now + .seconds(3)) == true)
  #expect(monitor.confirmed == disconnected)
}

@Test func noDisplayEventsCanEndSleepOrShortenTheWakeGracePeriod() throws {
  let normal = try reading("internal", extra: "external")
  let temporary = try reading()
  let now = ContinuousClock.now
  var monitor = DisplayRecovery()
  #expect(monitor.accept(normal, at: now) == true)
  monitor.sleep()
  monitor.invalidate()
  #expect(monitor.accept(temporary, at: now + .seconds(10)) == false)
  #expect(monitor.accept(temporary, at: now + .seconds(20)) == false)
  monitor.wake(at: now + .seconds(21))
  monitor.invalidate()
  #expect(monitor.accept(temporary, at: now + .seconds(22)) == false)
  #expect(monitor.accept(temporary, at: now + .seconds(25)) == false)
  #expect(monitor.confirmed == normal)
  #expect(monitor.accept(normal, at: now + .seconds(26)) == false)
  #expect(monitor.accept(normal, at: now + .seconds(27)) == true)
}

@Test func movingASpaceWithItsDisplayPreservesItsWorkspacesThroughASaveAndRedock() throws {
  let panel = ["panel": area, "dock": area.offsetBy(dx: 1440, dy: 0)]
  let normal = ["panel": "home", "dock": "work"]
  var d = Desktop()
  d.connect(panel, native: normal)
  d.add("edit", on: "dock")
  try d.execute(["window.focus", "edit"])
  try d.execute(["layout.set", "master"])
  try d.execute(["workspace.focus", "test"])
  d.add("run", on: "dock")
  d.followDesktops(["panel": ["home", "work"]])
  d.connect(["panel": area], native: ["panel": "work"])
  #expect(d.name == "test")
  #expect(d.current.order == ["run"])
  let bytes = try Snapshot(desktop: d, session: "test", minimized: []).data()
  d = try Snapshot.read(bytes, session: "test").desktop
  d.followDesktops(["panel": ["home"], "dock": ["work"]])
  d.connect(panel, native: normal)
  #expect(d.visible["dock"] == "test")
  try d.execute(["window.focus", "edit"])
  #expect(d.active == "dock")
  #expect(d.current.layout == .master)
}

@Test func undockingPreservesSeparateTilesWhenDisplaysShareTheSameSpaceUUID() {
  let displays = ["internal": area, "external": area.offsetBy(dx: 1440, dy: 0)]
  let shared = ["internal": "shared", "external": "shared"]
  var d = Desktop()
  d.connect(displays, native: shared)
  d.add("one", on: "internal")
  d.add("two", on: "external")
  let original = d.frames(gap: 0)
  d.followDesktops(["internal": ["shared"]])
  d.connect(["internal": area], native: ["internal": "shared"])
  #expect(d.frames(gap: 0) == ["one": area])
  d.followDesktops(["internal": ["shared"], "external": ["shared"]])
  d.connect(displays, native: shared)
  #expect(d.frames(gap: 0) == original)
}
