import Foundation
import HyprAvatarControl
import HyprIPC
import Testing

@testable import HyprAvatarApp

private let words = "Eins zwei drei vier. Fünf sechs sieben."

extension RuntimeFixture {
  fileprivate func perform(_ function: String, _ values: String = "{}") throws {
    try runtime.execute(["avatar.addon.call", "speaker", function, values])
  }

  fileprivate var speech: Speech? { shown.last?.speech }
  fileprivate func serial(_ function: String) -> Int? {
    shown.last?.figure.calls?[function]?.serial
  }

  /// The length of the sound that is audible now.
  fileprivate var audible: Double? {
    sounds.last.flatMap(\.self).flatMap { try? Recording(wav: $0).seconds }
  }
}

@MainActor private func onStage() async throws -> RuntimeFixture {
  let fixture = try await stageWithSpeaker(hears(words))
  try fixture.runtime.execute(["avatar.use", "speaker"])
  return fixture
}

@MainActor @Test func aRecordingPlaysWithItsSoundAndItsWords() async throws {
  let fixture = try await onStage()
  defer { fixture.close() }
  #expect(fixture.speech == nil && fixture.sounds.isEmpty)
  try fixture.perform("play")
  #expect(fixture.speech?.phrases.map(\.text) == ["Eins zwei drei vier.", "Fünf sechs sieben."])
  #expect(fixture.speech?.phrases.map(\.start) == [0, 1])
  #expect(abs(try #require(fixture.audible) - 2) < 0.01)
  try fixture.perform("seek", #"{"at":1}"#)
  #expect(fixture.speech?.phrases.map(\.text) == ["Fünf sechs sieben."])
  #expect(fixture.speech?.phrases.first?.words?.first == Span(start: 0, end: 0.25))
  #expect(abs(try #require(fixture.audible) - 1) < 0.01)
}

@MainActor @Test func theSubtitlesOfARecordingCanStayHidden() async throws {
  let fixture = try await onStage()
  defer { fixture.close() }
  try fixture.perform("subtitles", #"{"shown":false}"#)
  try fixture.perform("play")
  #expect(fixture.speech?.subtitles == false && fixture.audible != nil)
}

@MainActor
@Test(arguments: [
  ["avatar.addon.call", "speaker", "pause", "{}"], ["avatar.silence"], ["avatar.use", "axo"],
])
func whateverStopsARecordingAlsoStopsItsSound(_ command: [String]) async throws {
  let fixture = try await onStage()
  defer { fixture.close() }
  try fixture.perform("play")
  try fixture.runtime.execute(command)
  #expect(fixture.speech == nil && fixture.sounds.last == .some(nil))
  #expect(fixture.shown.last?.figure == .axo || fixture.serial("pause") == 1)
}

/// Two voices of the same figure would talk at once.
@MainActor @Test func otherWordsStopTheRecording() async throws {
  let fixture = try await onStage()
  defer { fixture.close() }
  try fixture.perform("play")
  try fixture.runtime.execute(["avatar.say", "Moment."])
  #expect(fixture.speech?.phrases.map(\.text) == ["Moment."] && fixture.serial("pause") == 1)
}

@MainActor @Test func aRecordingRestsAtItsEnd() async throws {
  let fixture = try await onStage()
  defer { fixture.close() }
  try fixture.perform("seek", #"{"at":1.9}"#)
  #expect(await eventually { fixture.speech == nil && fixture.serial("pause") == 1 })
}

private let talk = #"""
  {"take":"speaker","slides":[{"card":{"title":"a"}},{"card":{"title":"b"},"at":"fünf sechs"},
  {"card":{"title":"c","items":["x","y"]},"shown":1,"at":1.25}]}
  """#

@MainActor @Test func aRecordingGivesATalk() async throws {
  let fixture = try await stageWithSpeaker(hears(words))
  defer { fixture.close() }
  let reply = try fixture.runtime.execute(["avatar.deck.open", talk])
  #expect(reply["problems"] == nil && reply["playing"] as? Bool == true)
  #expect(fixture.shown.last?.figure.addon == "speaker" && fixture.audible != nil)
  #expect(fixture.speech?.phrases.count == 2)
  let before = try #require(fixture.shown.last { $0.speech == nil })
  #expect(before.figure.addon == "speaker" && before.figure.calls?["seek"]?.serial == 0)
}

@MainActor @Test func theRecordingFollowsWhoeverTurnsThePages() async throws {
  let fixture = try await stageWithSpeaker(hears(words))
  defer { fixture.close() }
  try fixture.runtime.execute(["avatar.deck.open", talk])
  try fixture.runtime.execute(["avatar.deck.go", "pause"])
  #expect(fixture.speech == nil && fixture.serial("seek") == 1 && fixture.serial("pause") == 1)
  try fixture.runtime.execute(["avatar.deck.go", "2"])
  #expect(fixture.serial("seek") == 2 && fixture.serial("pause") == 2)
  #expect(fixture.shown.last?.figure.calls?["seek"]?.values["at"] == .number(0.7))
  #expect(fixture.speech == nil)
  try fixture.runtime.execute(["avatar.deck.go", "play"])
  #expect(fixture.speech?.phrases.map(\.text) == ["vier.", "Fünf sechs sieben."])
  try fixture.runtime.execute(["avatar.deck.go", "1"])
  #expect(fixture.serial("seek") == 4, "a way back also starts the recording anew")
  #expect(fixture.shown.last?.figure.calls?["seek"]?.values["at"] == .number(0))
}

/// The end of a talk leaves the stage as it was, but the recording does not start again.
@MainActor @Test func afterATalkTheRecordingRests() async throws {
  let fixture = try await onStage()
  defer { fixture.close() }
  try fixture.perform("play")
  try fixture.runtime.execute(["avatar.deck.open", talk])
  try fixture.runtime.execute(["avatar.deck.close"])
  #expect(fixture.shown.last?.figure.addon == "speaker" && fixture.speech == nil)
  #expect(fixture.serial("play") == 0 && fixture.serial("seek") == 0)
}

@MainActor @Test func aTalkNeedsAKnownRecordingAndItsWords() async throws {
  let fixture = try await stageWithSpeaker(hears(words))
  defer { fixture.close() }
  for deck in [
    talk.replacing("speaker", with: "nobody"), talk.replacing("fünf sechs", with: "acht"),
  ] {
    #expect(throws: CommandError.self) {
      try fixture.runtime.execute(["avatar.deck.open", deck])
    }
  }
}

@MainActor @Test func aFilmShowsTheRecordingWithItsWholeSound() async throws {
  let fixture = try await stageWithSpeaker(hears(words))
  defer { fixture.close() }
  let file = fixture.environment.root.appending(path: "a.mp4").path
  let film = "{\"file\":\"\(file)\",\"deck\":\(talk)}"
  let reply = try fixture.runtime.execute(["avatar.film.export", film])
  #expect(reply["problems"] == nil && reply["seconds"] as? Double == 2)
  #expect(await eventually { !fixture.shoots.isEmpty })
  let script = try #require(fixture.shoots.first?.talk).script()
  #expect((script.opening["figure"] as? Message)?["addon"] as? String == "speaker")
  #expect(script.sound.parts.map(\.start) == [0] && script.sound.rate == 48_000)
  #expect(abs(script.sound.parts[0].recording.seconds - 2) < 0.01)
  let starts = script.cues.reduce(into: [Double]()) { starts, cue in
    if (cue.state["deck"] as? Message)?["slide"] as? Int == starts.count + 1 {
      starts.append(cue.seconds)
    }
  }
  #expect(starts.count == 3 && zip(starts, [0, 0.7, 1.25]).allSatisfy { abs($0 - $1) < 1e-6 })
  #expect(script.seconds == 2)
  fixture.shoots.first?.end(nil)
}
