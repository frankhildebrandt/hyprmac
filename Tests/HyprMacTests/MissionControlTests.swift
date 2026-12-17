import Foundation
import Testing

@testable import HyprMacKit

private func space(_ n: Int, type: Int = 0) -> Object {
  ["ManagedSpaceID": n, "uuid": "uuid-\(n)", "type": type]
}

private func row(_ display: String, _ current: Int, _ spaces: [Object]) -> Object {
  ["Display Identifier": display, "Current Space": space(current), "Spaces": spaces]
}

private var rows: [Object] {
  [
    row("left", 11, [space(13), space(11)]),
    row("right", 3, [space(3), space(8)]),
  ]
}

@Test func eachDisplayUsesItsCurrentSpaceAndKeepsTheMissionControlOrder() throws {
  let map = try #require(MissionControl(rows, displays: ["left", "right"]))
  #expect(map.current == ["left": "uuid-11", "right": "uuid-3"])
  #expect(map.displays["left"]?.map(\.id) == [13, 11])
}

@Test func onlyDeferredWindowsStillOnAnInactiveSourceAreSuspended() throws {
  let map = try #require(MissionControl(rows, displays: ["left", "right"]))
  let sources = [
    "waiting": NativeDesktop(display: "left", uuid: "uuid-13"),
    "ready": NativeDesktop(display: "left", uuid: "uuid-11"),
    "disconnected": NativeDesktop(display: "absent", uuid: "uuid-9"),
    "retired": NativeDesktop(display: "right", uuid: "uuid-10"),
  ]
  #expect(map.inactiveRelocations(sources) == ["waiting"])
}

@Test func membershipResolvesAnInactiveSpaceEvenWhenItsWindowFrameIsOnADifferentMonitor() throws {
  let map = try #require(MissionControl(rows, displays: ["left", "right"]))
  #expect(map.screen(for: [13], near: "right") == NativeDesktop(display: "left", uuid: "uuid-13"))
  #expect(map.screen(for: [8], near: "left") == NativeDesktop(display: "right", uuid: "uuid-8"))
  #expect(map.screen(for: [3, 8], near: "right") == nil)
  #expect(map.screen(for: [], near: "left") == nil)
}

@Test func fullScreenAndSplitViewSpacesAreNotTilingSurfaces() throws {
  let data = [row("left", 2, [space(1), space(2, type: 4)]), row("right", 3, [space(3)])]
  let map = try #require(MissionControl(data, displays: ["left", "right"]))
  #expect(map.current == ["right": "uuid-3"])
  #expect(map.screen(for: [2], near: "left") == nil)
  #expect(map.screen(for: [1], near: "left")?.uuid == "uuid-1")
}

@Test func sharedSpacesStillGiveEachMonitorAnIndependentLayout() throws {
  let main = [row("Main", 5, [space(5), space(6)])]
  let map = try #require(MissionControl(main, displays: ["left", "right"], separate: false))
  #expect(map.current == ["left": "uuid-5", "right": "uuid-5"])
  #expect(map.screen(for: [5], near: "right")?.display == "right")
  #expect(map.screen(for: [6], near: "left")?.display == "left")
  let single = try #require(MissionControl(main, displays: ["only"]))
  #expect(single.current == ["only": "uuid-5"])
}

@Test func anIncompleteOrAmbiguousSpaceListCannotReplaceTheLastGoodMapping() {
  let broken = [
    row("left", 9, [space(1)]),
    row("left", 1, [space(1), space(1)]),
    row("left", 1, [["ManagedSpaceID": 1, "type": 0, "uuid": ""]]),
  ]
  for value in broken { #expect(MissionControl([value], displays: ["left"]) == nil) }
  #expect(MissionControl(rows, displays: ["left", "right", "other"]) == nil)
}
