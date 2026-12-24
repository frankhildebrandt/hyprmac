import CoreGraphics
import Foundation
import Testing

@testable import HyprMacKit

private let area = CGRect(x: -800, y: 30, width: 800, height: 600)

@Test func dwindleSplitsTheFocusedTileAlongItsLongerDimension() {
  var space = Workspace()
  space.insert("a", in: area)
  space.insert("b", in: area)
  space.focus = "a"
  space.insert("c", in: area)
  #expect(
    space.frames(in: area, gap: 10) == [
      "a": CGRect(x: -790, y: 40, width: 385, height: 285),
      "b": CGRect(x: -395, y: 40, width: 385, height: 580),
      "c": CGRect(x: -790, y: 335, width: 385, height: 285),
    ])
}

@Test func masterReservesItsOwnRatioAndReturnsToTheDwindleTree() {
  var space = Workspace()
  for id in ["a", "b", "c"] { space.insert(id, in: area) }
  let original = space.frames(in: area, gap: 0)
  space.layout = .master
  space.masterRatio = 0.6
  #expect(space.frames(in: area, gap: 0)["c"] == CGRect(x: -320, y: 330, width: 320, height: 300))
  space.layout = .dwindle
  #expect(space.frames(in: area, gap: 0) == original)
}

@Test func floatingRemovesATileAndRestoresItsSavedGeometry() {
  var space = Workspace()
  space.insert("a", in: area)
  space.insert("b", in: area)
  let original = area.insetBy(dx: 120, dy: 80)
  space.setFloating("a", frame: original)
  #expect(space.frames(in: area, gap: 0) == ["a": original, "b": area])
  space.remove("b")
  #expect(space.frames(in: area, gap: 0) == ["a": original])
}

@Test func workspaceChangesAreLocalAndFocusFollowsAnAlreadyVisibleWorkspace() throws {
  var desktop = Desktop()
  desktop.connect(["left": area, "right": area.offsetBy(dx: 800, dy: 0)])
  desktop.add("a", on: "left")
  desktop.add("b", on: "right")
  try desktop.execute(["workspace.focus", "code"])
  #expect(desktop.frames(gap: 0) == ["b": area.offsetBy(dx: 800, dy: 0)])
  try desktop.execute(["workspace.focus", "2"])
  #expect(desktop.active == "right")
  #expect(desktop.visible["left"] == "code")
  try desktop.execute(["workspace.focus", "1"])
  #expect(desktop.current.focus == "a")
}

@Test func rulePlacesAFloatingWindowOnABackgroundWorkspaceWithoutStealingFocus() throws {
  var d = Desktop()
  d.connect(["left": area])
  d.add("a", on: "left")
  let rule = Rule(bundle: "com.example", title: "Report", workspace: "work", floating: true)
  let frame = area.insetBy(dx: 80, dy: 80)
  d.discover("b", on: "left", bundle: "com.example", title: "Report 1", frame: frame, rules: [rule])
  #expect(d.current.focus == "a")
  #expect(d.frames(gap: 0) == ["a": area])
  try d.execute(["workspace.focus", "work"])
  #expect(d.current.floating["b"] == frame)
}

@Test func movingAWindowPreservesFloatingStateAndReflowsTheOldWorkspace() throws {
  var d = Desktop()
  d.connect(["left": area])
  d.add("a", on: "left")
  d.add("b", on: "left")
  try d.execute(["window.set_floating", "b", "true"])
  let frame = d.current.floating["b"]
  #expect(frame != nil)
  try d.execute(["window.move", "b", "work"])
  #expect(d.frames(gap: 0) == ["a": area])
  #expect(d.spaces["work"]?.floating["b"] == frame)
}

@Test func splitRatioSurvivesLayoutSwitches() throws {
  var d = Desktop()
  d.connect(["left": area])
  for id in ["a", "b"] { d.add(id, on: "left") }
  try d.execute(["layout.ratio", "0.65"])
  try d.execute(["layout.set", "master"])
  try d.execute(["layout.ratio", "0.4"])
  #expect(d.frames(gap: 0)["a"]?.width == 320)
  try d.execute(["layout.set", "dwindle"])
  #expect(d.frames(gap: 0)["a"]?.width == 520)
}

@Test func focusingAWindowRevealsItsWorkspace() throws {
  var d = Desktop()
  d.connect(["left": area])
  d.add("a", on: "left")
  try d.execute(["workspace.focus", "work"])
  try d.execute(["window.focus", "a"])
  #expect(d.current.focus == "a")
  #expect(d.name == "1")
}

@Test func stateRestoresWindowsOnlyWithinTheSameBoot() throws {
  var d = Desktop()
  d.connect(["left": area])
  d.add("a", on: "left")
  try d.execute(["layout.set", "master"])
  let bytes = try Snapshot(desktop: d, session: "boot", minimized: ["a"]).data()
  let same = try Snapshot.read(bytes, session: "boot")
  #expect(same.desktop.spaces == d.spaces)
  #expect(same.minimized == ["a"])
  let fresh = try Snapshot.read(bytes, session: "later")
  #expect(fresh.desktop.spaces["1"]?.layout == .master)
  #expect(fresh.desktop.owner(of: "a") == nil)
  #expect(fresh.minimized.isEmpty)
}

@Test func onlyWindowsMinimizedByTheManagerAreRestored() throws {
  var desktop = Desktop.tiled(["a"])
  try desktop.execute(["workspace.focus", "2"])
  #expect(desktop.visibility(of: "2", minimized: true, owned: false) == .leave)
  #expect(desktop.visibility(of: "2", minimized: true, owned: true) == .restore)
  #expect(desktop.visibility(of: "1", minimized: false, owned: false) == .minimize)
  #expect(desktop.visibility(of: "1", minimized: true, owned: false) == .leave)
}

@Test func userMinimizedWindowKeepsItsSplitButLeavesNoGap() throws {
  var d = Desktop()
  d.connect(["left": area])
  for id in ["a", "b"] { d.add(id, on: "left") }
  let full = d.frames(gap: 0)
  #expect(d.frames(gap: 0, excluding: ["a"]) == ["b": area])
  #expect(d.frames(gap: 0) == full)
}

@Test func masterDistributesGapsEvenlyAcrossThreeStackedWindows() {
  var space = Workspace(layout: .master)
  for id in ["a", "b", "c", "d"] { space.insert(id, in: area) }
  let frames = space.frames(in: area, gap: 12)
  #expect(frames["b"]?.height == 184)
  #expect(frames["d"]?.height == 184)
}

@Test func invalidOrRepeatedWindowIDsCannotBeRestoredFromDisk() throws {
  var d = Desktop()
  d.connect(["left": area])
  d.add("a", on: "left")
  d.spaces["duplicate"] = d.current
  let bytes = try Snapshot(desktop: d, session: "boot", minimized: []).data()
  #expect(throws: CommandError.self) { try Snapshot.read(bytes, session: "boot") }
}
