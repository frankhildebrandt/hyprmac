import Foundation
import HyprAvatarControl
import HyprIPC
import Testing

@testable import HyprAvatarApp

private func state(after commands: [[String]]) throws -> StageState {
  let lights = LightTable()
  var state = try StageState(light: "day", camera: .full, lights: lights)
  for args in commands { try state.apply(args, lights: lights) }
  return state
}

@Test func theStageStartsWithAFigureInTheMiddleFacingTheAudience() throws {
  let start = try state(after: [])
  #expect(start.avatar.x == 0 && start.avatar.z == 0 && start.avatar.yaw == 0)
  #expect(start.avatar.gesture == nil && start.avatar.mood == nil)
  #expect(start.room.backdrop == "#ffffff")
}

@Test func movingKeepsTheDirectionAndTurningKeepsTheMark() throws {
  let moved = try state(after: [["avatar.turn", "30"], ["avatar.move", "-1.5", "2"]])
  #expect(moved.avatar.x == -1.5 && moved.avatar.z == 2 && moved.avatar.yaw == 30)
}

@Test func theSameGestureCanPlayTwice() throws {
  let once = try state(after: [["avatar.gesture", "wave"]])
  let twice = try state(after: [["avatar.gesture", "wave"], ["avatar.gesture", "wave"]])
  #expect(once.avatar.gesture?.name == .wave && twice.avatar.gesture?.name == .wave)
  #expect(once.avatar.gesture != twice.avatar.gesture)
}

@Test func aNamedLightReplacesTheRoomAndASceneChangeEndsIt() throws {
  let lit = try state(after: [
    ["avatar.scene.set", #"{"spots":[{"id":"mine"}]}"#], ["avatar.light", "stage"],
  ])
  #expect(lit.light == "stage")
  #expect(!lit.room.spots.contains { $0.id == "mine" })
  let edited = try state(after: [
    ["avatar.light", "stage"], ["avatar.scene.set", #"{"ambient":0.9}"#],
  ])
  #expect(edited.light == nil)
  #expect(edited.room.spots == lit.room.spots)
}

@Test func anInvalidCommandLeavesTheStateUntouched() throws {
  var stage = try state(after: [["avatar.light", "stage"]])
  let before = stage
  let full = #"{"ambient":0.1,"spots":[{"id":"x"},{"id":"y"},{"id":"z"}]}"#
  for args in [["avatar.scene.set", full], ["avatar.light", "unknown"], ["avatar.turn", "far"]] {
    #expect(throws: CommandError.self) { try stage.apply(args, lights: LightTable()) }
    #expect(stage == before)
  }
}

@Test func everyBuiltInLightFitsTheRoom() throws {
  for name in LightTable().names {
    let room = try LightTable().room(name)
    #expect(room.spots.count <= Room.maxSpots, "\(name)")
    #expect(room.ambient > 0, "\(name)")
  }
}

@Test func thePageReceivesTheCompleteState() throws {
  let stage = try state(after: [["avatar.gesture", "nod"], ["avatar.camera", "close"]])
  let page = try stage.message()
  #expect(page["camera"] as? String == "close")
  #expect((page["room"] as? Message)?["ambient"] as? Double == 1)
  let avatar = try #require(page["avatar"] as? Message)
  #expect((avatar["gesture"] as? Message)?["name"] as? String == "nod")
}

@Test func theHolodeckIsALightAndABackdropWithoutAPhoto() throws {
  var stage = try state(after: [])
  for args in [
    ["avatar.light", "holodeck"], ["avatar.scene.set", #"{"backdrop":"holodeck","ambient":0.3}"#],
  ] {
    stage.photo = Photo(source: "/photos/a.jpg")
    try stage.apply(args, lights: LightTable())
    #expect(stage.room.backdrop == "holodeck" && stage.photo == nil)
  }
  stage.photo = Photo(source: "/photos/a.jpg")
  try stage.apply(["avatar.scene.set", #"{"ambient":0.5}"#], lights: LightTable())
  #expect(stage.photo != nil)
}

@Test func aMoodStaysUntilItIsNeutralAgain() throws {
  let happy = try state(after: [["avatar.mood", "happy"], ["avatar.gesture", "clap"]])
  #expect(happy.avatar.mood == .happy)
  let neutral = try state(after: [["avatar.mood", "happy"], ["avatar.mood", "neutral"]])
  #expect(neutral.avatar.mood == nil)
}

@Test func aSceneFromBeforeTheMoodsStillLoads() throws {
  let old = #"{"x":1,"z":0,"yaw":0}"#
  let presenter = try JSONDecoder().decode(StageState.Presenter.self, from: Data(old.utf8))
  #expect(presenter.x == 1 && presenter.mood == nil)
}
