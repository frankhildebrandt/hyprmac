import HyprAvatarControl
import HyprIPC
import Testing

@testable import HyprAvatarApp

/// What the user can do after these commands.
@MainActor private func actions(
  after commands: [[String]] = [], addons: [(id: String, kind: String)] = []
) throws -> StageActions {
  let fixture = try RuntimeFixture()
  defer { fixture.close() }
  try fixture.runtime.start()
  for addon in addons { try fixture.install(addon.id, addon.kind) }
  for command in commands { try fixture.runtime.execute(command) }
  return try #require(fixture.runtime.actions)
}

private func chosen(_ actions: [StageAction]) -> [String] {
  actions.filter(\.isOn).map(\.title)
}

private func possible(_ actions: [StageAction]) -> [String] {
  actions.filter(\.isEnabled).map(\.title)
}

private let talk = [
  "avatar.deck.open", #"{"slides":[{"card":{"title":"One"}},{"card":{"title":"Two"}}]}"#,
]

@MainActor @Test func everyChoiceMarksWhatIsOnTheStage() throws {
  let usual = try actions()
  #expect(chosen(usual.lights) == ["Holodeck"] && chosen(usual.cameras) == ["Figure and Props"])
  #expect(chosen(usual.moods) == ["Neutral"] && chosen(usual.figures) == ["Axo"])
  #expect(chosen(usual.rooms) == ["Empty Stage"] && chosen(usual.designs) == ["Hologram"])
  let changed = try actions(
    after: [
      ["avatar.light", "night"], ["avatar.camera", "close"], ["avatar.mood", "sad"],
      ["avatar.use", "robot"], ["avatar.use", "gallery"],
    ], addons: [("robot", "avatar"), ("gallery", "room")])
  #expect(chosen(changed.lights) == ["Night"] && chosen(changed.cameras) == ["Face"])
  #expect(chosen(changed.moods) == ["Sad"] && chosen(changed.figures) == ["robot"])
  #expect(chosen(changed.rooms) == ["gallery"])
}

@MainActor @Test func anOwnSceneIsNoneOfTheLights() throws {
  let actions = try actions(after: [["avatar.scene.set", #"{"ambient":0.2}"#]])
  #expect(chosen(actions.lights) == [])
}

@MainActor @Test func aPropIsPlacedAndTakenOffAgain() throws {
  let addons = [("lamp", "prop")]
  let empty = try actions(addons: addons)
  #expect(empty.props.prefix(1) == [StageAction("lamp", .setProp, #"{"id":"lamp"}"#)])
  let placed = try actions(
    after: [["avatar.prop.set", #"{"id":"lamp"}"#]] + [
      ["avatar.prop.set", #"{"id":"left","addon":"lamp"}"#]
    ], addons: addons)
  #expect(
    placed.props.prefix(2) == [
      StageAction("lamp", .removeProp, "lamp", isOn: true),
      StageAction("lamp (left)", .removeProp, "left", isOn: true),
    ])
}

@MainActor @Test func aTalkCanOnlyGoWhereItHasSlides() throws {
  let none = try actions()
  #expect(possible([none.next, none.previous, none.playback, none.endTalk]) == [])
  let first = try actions(after: [talk])
  #expect(first.next.isEnabled && !first.previous.isEnabled && first.endTalk.isEnabled)
  let last = try actions(after: [talk, ["avatar.deck.go", "last"]])
  #expect(!last.next.isEnabled && last.previous.isEnabled)
}

@MainActor @Test func playbackPausesATalkThatTurnsItsOwnPages() throws {
  #expect(try actions(after: [talk]).playback.args == ["avatar.deck.go", "play"])
  let playing = try actions(after: [talk, ["avatar.deck.go", "play"]])
  #expect(playing.playback.args == ["avatar.deck.go", "pause"])
}

@MainActor @Test func onlyWhatIsThereCanBeEnded() throws {
  let empty = try actions()
  #expect(
    possible([empty.closeDisplay, empty.removePhoto, empty.silence, empty.cancelExport]) == [])
  let busy = try actions(after: [
    ["avatar.display.set", #"{"card":{"title":"One"}}"#], ["avatar.say", "Hello there."],
  ])
  #expect(busy.closeDisplay.isEnabled && busy.silence.isEnabled)
}

@MainActor @Test func anExportNeedsATalkAndRunsAlone() throws {
  let none = try actions()
  #expect(!none.exportFilm.isEnabled)
  let fixture = try RuntimeFixture()
  defer { fixture.close() }
  try fixture.runtime.start()
  try fixture.runtime.execute(talk)
  #expect(fixture.runtime.actions?.exportFilm.isEnabled == true)
  let file = fixture.environment.root.appending(path: "talk.mp4").path
  try fixture.runtime.execute(["avatar.film.export", #"{"file":"\#(file)"}"#])
  let actions = try #require(fixture.runtime.actions)
  #expect(!actions.exportFilm.isEnabled && !actions.exportSlides.isEnabled)
  #expect(actions.cancelExport.isEnabled)
}

@MainActor @Test func theMicrophoneActionShowsWhetherItIsOn() throws {
  let (off, on) = (try actions(), try actions(after: [["avatar.microphone", "on"]]))
  #expect(!off.microphone.isOn && on.microphone.isOn)
}

@MainActor @Test func theMirrorActionShowsWhetherItIsOn() throws {
  let (off, on) = (try actions(), try actions(after: [["avatar.mirror", "on"]]))
  #expect(!off.mirror.isOn && on.mirror.isOn)
}
