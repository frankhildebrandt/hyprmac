import CoreGraphics
import HyprAvatarControl
import Testing

@testable import HyprAvatarApp

private let size = CGSize(width: 1160, height: 600)

@MainActor private func plan(after commands: [[String]] = []) throws -> FloorPlan {
  let fixture = try RuntimeFixture()
  defer { fixture.close() }
  try fixture.runtime.start()
  try fixture.install("lamp")
  for command in commands { try fixture.runtime.execute(command) }
  return try FloorPlan(#require(fixture.runtime.actions))
}

/// Seen from above with the audience at the lower edge.
@MainActor @Test func theAudienceSitsBelowThePlan() throws {
  let plan = try plan()
  let middle = plan.point(x: 0, z: 0, in: size)
  #expect(middle.x == 580)
  #expect(plan.point(x: 0, z: 1, in: size).y > middle.y)
  #expect(plan.point(x: 1, z: 0, in: size).x > middle.x)
}

@MainActor @Test func aPointOnThePlanIsAMarkOnTheStage() throws {
  let plan = try plan()
  let mark = plan.mark(at: plan.point(x: -1.5, z: 0.5, in: size), in: size)
  #expect(mark.x == -1.5 && mark.z == 0.5)
}

@MainActor @Test func nothingLeavesThePlan() throws {
  let plan = try plan()
  let mark = plan.mark(at: CGPoint(x: -500, y: 9000), in: size)
  #expect(mark.x == -5.8 && mark.z == 3.5)
}

@MainActor @Test func theFigureAndEveryPropCanBeMoved() throws {
  let plan = try plan(after: [
    ["avatar.move", "-1", "0.5"], ["avatar.prop.set", #"{"id":"lamp","x":2,"z":1}"#],
  ])
  #expect(plan.pieces.map(\.title) == ["Axo", "lamp"])
  #expect(plan.pieces.map(\.x) == [-1, 2] && plan.pieces.map(\.z) == [0.5, 1])
  #expect(plan.pieces[0].command(-2, 1.5) == ["avatar.move", "-2.0", "1.5"])
  let command = plan.pieces[1].command(-2, 1.5)
  let patch = try PropPatch(command[1])
  #expect(command[0] == "avatar.prop.set" && patch.id == "lamp")
}

/// Somebody may have sent it further away than the plan usually shows.
@MainActor @Test func thePlanGrowsWithAFarFigure() throws {
  let plan = try plan(after: [["avatar.move", "0", "9"]])
  #expect(plan.point(x: 0, z: 9, in: size).y <= size.height)
}
