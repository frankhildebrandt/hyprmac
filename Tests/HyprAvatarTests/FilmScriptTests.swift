import Foundation
import HyprAvatarControl
import HyprIPC
import Testing

@testable import HyprAvatarApp

/// The first state that shows this slide, counted from 1.
private func start(of slide: Int, in script: FilmScript) -> Double? {
  script.cues.first { ($0.state["deck"] as? Message)?["slide"] as? Int == slide }?.seconds
}

private func prop(_ id: String) throws -> Addon {
  let manifest =
    #"{"format":1,"id":"\#(id)","name":"\#(id)","kind":"prop","main":"main.js","prompt":"A \#(id)"}"#
  return Addon(manifest: try AddonManifest(manifest), revision: 1)
}

@MainActor @Test func aFilmTurnsItsPagesAtTheTimesOfTheLiveTalk() throws {
  let script = try script(
    #"{"seconds":4,"slides":[{"card":{"title":"a"}},{"card":{"title":"b","items":["x","y"]},"shown":1},{"card":{"title":"c"},"seconds":1.5}]}"#
  )
  #expect(start(of: 1, in: script) == 0)
  #expect(start(of: 2, in: script) == 4)
  #expect(start(of: 3, in: script) == 8)
  #expect(script.seconds == 9.5)
  let steps = script.cues.compactMap { ($0.state["deck"] as? Message)?["step"] as? Int }
  #expect(steps == [1, 2])
}

/// Before the first slide there is only the stage.
@MainActor @Test func aFilmOpensOnTheEmptyStage() throws {
  let script = try script(#"{"slides":[{"card":{"title":"a"}}]}"#)
  #expect(script.opening["deck"] == nil && script.opening["display"] == nil)
  #expect(script.cues.first?.state["display"] != nil)
  #expect(script.seconds == 5.5)
}

/// A talk that never ends live is told once.
@MainActor @Test func aLoopIsFilmedOnce() throws {
  let script = try script(
    #"{"loop":true,"autoplay":true,"seconds":2,"slides":[{"card":{"title":"a"}},{"card":{"title":"b"}}]}"#
  )
  #expect(script.seconds == 4)
}

@MainActor @Test func theVoiceBeginsWithItsWordsAndSetsThePace() throws {
  let script = try script(
    #"{"slides":[{"card":{"title":"a"},"say":"Guten Tag."},{"card":{"title":"b"},"say":"Bis bald."}]}"#
  )
  let spoken = script.cues.filter { $0.state["speech"] != nil }
  #expect(spoken.map(\.seconds) == [0, 2.2])
  #expect(script.sound.parts.map(\.start) == [0, 2.2])
  #expect(script.sound.parts.map(\.recording.seconds) == [1, 0.9])
  #expect(abs(script.seconds - 4.3) < 1e-6)
}

@MainActor @Test func withoutAVoiceTheFigureKeepsItsSubtitles() throws {
  let script = try script(
    #"{"slides":[{"card":{"title":"a"},"say":"Guten Tag."}]}"#, isSilent: true)
  #expect(script.cues.contains { $0.state["speech"] != nil })
  #expect(script.sound.parts.isEmpty)
}

/// The mouth moves to a song that somebody adds later.
@MainActor @Test func aFigureCanMoveItsLipsWithoutSoundAndSubtitles() throws {
  let script = try script(
    #"{"slides":[{"say":"Guten Tag.","silent":true,"subtitles":false},{"say":"Bis bald."}]}"#)
  #expect(script.sound.parts.map(\.recording.seconds) == [0.9])
  let spoken = script.cues.compactMap { $0.state["speech"] as? Message }
  #expect(spoken.map { $0["subtitles"] as? Bool } == [false, nil])
  #expect((spoken[0]["phrases"] as? [Message])?.count == 1)
}

@Test func theVoiceDoesNotRecordSilentWords() throws {
  let deck =
    #"{"slides":[{"say":"La.","silent":true},{"say":"Hallo."},{"say":"Na.","subtitles":false}]}"#
  #expect(AvatarCommand.words(["avatar.deck.open", deck]) == ["Hallo.", "Na."])
  #expect(try DeckPlan(deck).deck(pages: [], side: .right) { $0 }.words == ["Hallo.", "Na."])
  for field in ["silent", "subtitles"] {
    #expect(throws: CommandError.self) {
      try DeckPlan(#"{"slides":[{"card":{"title":"a"},"\#(field)":true}]}"#)
    }
  }
}

/// The next slide says nothing, so the sound stops with the words.
@MainActor @Test func aSlideThatEndsEarlyCutsTheVoice() throws {
  let script = try script(
    #"{"slides":[{"card":{"title":"a"},"say":"Guten Tag zusammen.","seconds":1},{"card":{"title":"b"}}]}"#
  )
  #expect(script.sound.parts.map(\.recording.seconds) == [1])
}

@MainActor @Test func aNoticeOfASlideEndsAfterItsOwnTime() throws {
  let script = try script(
    #"{"slides":[{"card":{"title":"a"},"seconds":6,"commands":[["avatar.notice.set",{"title":"Hi","seconds":2.5}]]}]}"#
  )
  let last = script.cues.last { $0.state["notices"] != nil }
  #expect(last?.seconds == 0)
  #expect(script.cues.last?.seconds == 2.5)
}

/// The time that is left follows the film and not the time in which it is made.
@MainActor @Test func aCountdownRunsWithTheFilm() throws {
  let script = try script(
    #"{"slides":[{"card":{"title":"a"},"seconds":3},{"card":{"timer":{"seconds":20}}}]}"#)
  let first = try #require(script.cues.first { $0.state["timer"] != nil })
  #expect(first.seconds == 3)
  #expect((first.state["timer"] as? Message)?["remaining"] as? Double == 20)
  #expect((script.cues.last?.state["effect"] as? Message)?["name"] as? String == "pulse")
  #expect(script.cues.last?.seconds == 23)
}

@MainActor @Test func aFilmTellsWhichCommandsFail() throws {
  let script = try script(
    #"{"slides":[{"card":{"title":"a"},"commands":[["avatar.prop.remove","wheel"]]}]}"#)
  #expect(script.problems.count == 1)
}

/// Nobody has seen the prop yet, so it appears where the known size leaves room for it.
@MainActor @Test func aMeasuredPropAppearsAtItsFreeSpot() throws {
  let addon = try prop("wheel")
  let deck =
    #"{"side":"right","slides":[{"card":{"title":"a"},"commands":[["avatar.prop.set",{"id":"wheel"}]]}]}"#
  func places(_ sizes: [String: Box]) throws -> [Double] {
    try script(deck, addons: ["wheel": addon], sizes: sizes).cues
      .compactMap { ($0.state["props"] as? [Message])?.first?["x"] as? Double }
  }
  let box = Box(x: 0, y: 0, z: 0, width: 1.4, height: 1, depth: 1)
  let unknown = try places([:])
  let known = try places([addon.source: box])
  #expect(known.count == unknown.count && known != unknown)
  #expect(known.allSatisfy { $0 < -0.5 })
}

/// A film of the open talk begins like the talk did, whatever its slides have changed meanwhile.
@MainActor @Test func theOpenTalkIsFilmedFromTheStageBeforeIt() throws {
  let fixture = try RuntimeFixture()
  defer { fixture.close() }
  try fixture.runtime.start()
  let deck =
    #"{"slides":[{"card":{"title":"a"},"commands":[["avatar.light","night"],["avatar.move",1,0]]},{"card":{"title":"b"}}]}"#
  try fixture.runtime.execute(["avatar.light", "day"])
  try fixture.runtime.execute(["avatar.notice.set", #"{"title":"Post"}"#])
  try fixture.runtime.execute(["avatar.deck.open", deck])
  let stage = try #require(fixture.shown.last).beforeTalk(LightTable(), [:])
  #expect(stage.light == "day" && stage.avatar.x == 0)
  #expect(stage.deck == nil && stage.display == nil && stage.notices == nil)
}
