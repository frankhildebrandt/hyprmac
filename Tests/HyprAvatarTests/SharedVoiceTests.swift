import Foundation
import HyprAvatarControl
import HyprIPC
import Synchronization
import Testing

@testable import HyprAvatarApp

/// Room for two of the sentences below and a half.
private let small = 2500
private let four = ["Eins.", "Zwei.", "Drei.", "Vier."]

/// Open a talk with one sentence for each slide on the stage.
@MainActor private func open(_ texts: [String], in studio: Studio) async throws {
  let slides = texts.map { ["card": ["title": "a"], "say": $0] as Message }
  _ = try await studio.fixture.call("avatar.deck.open", ["deck": ["slides": slides]])
}

@MainActor private func filmOpenTalk(in studio: Studio) throws {
  try studio.fixture.runtime.execute([
    "avatar.film.export", Wire.encode(["file": studio.file, "replace": true]),
  ])
}

/// The words of the talk may be found long after its last recording is there.
@MainActor @Test func aLongFilmKeepsItsSoundWhileItWaitsForTheWords() async throws {
  let release = DispatchSemaphore(value: 0)
  let studio = try Studio.speaking(FakeGoogle(), limit: small) { _, _ in
    release.wait()
    return []
  }
  defer { studio.fixture.close() }
  try await open(four, in: studio)
  try filmOpenTalk(in: studio)
  try studio.fixture.runtime.execute(["avatar.deck.close"])
  for _ in four { release.signal() }
  #expect(await eventually { !studio.fixture.shoots.isEmpty })
  let shoot = try #require(studio.fixture.shoots.first)
  #expect(shoot.talk.script().sound.parts.count == 4)
  shoot.end(nil)
}

@MainActor @Test func theStageWaitsForWhatAFilmHasAlreadyAskedFor() async throws {
  let google = FakeGoogle()
  let studio = try Studio.speaking(google)
  defer { studio.fixture.close() }
  google.answer(200, after: 0.4)
  try studio.export(sentences("Guten Tag."))
  #expect(await eventually { google.requests.count == 1 })
  _ = try await studio.fixture.call("avatar.say", ["text": "Guten Tag."])
  #expect(google.requests.count == 1 && studio.fixture.sounds.last ?? nil != nil)
  studio.fixture.shoots.first?.end(nil)
}

@MainActor @Test func aFilmThatStartsAgainDoesNotPayAgain() async throws {
  let google = FakeGoogle()
  let studio = try Studio.speaking(google)
  defer { studio.fixture.close() }
  google.answer(200, after: 0.4)
  try studio.export(sentences("Guten Tag."))
  #expect(await eventually { google.requests.count == 1 })
  try studio.cancel()
  try studio.export(sentences("Guten Tag."))
  #expect(await eventually { !studio.fixture.shoots.isEmpty })
  #expect(google.requests.count == 1)
  studio.fixture.shoots.first?.end(nil)
}

/// macOS still listens to a sentence that nobody has needed for a while, and the key is gone.
@MainActor @Test func aFilmDoesNotWaitForeverForTheWordsOfAnOldSentence() async throws {
  let release = DispatchSemaphore(value: 0)
  let studio = try Studio.speaking(FakeGoogle(), limit: small) { _, _ in
    release.wait()
    return []
  }
  defer { studio.fixture.close() }
  for text in four { _ = try await studio.fixture.call("avatar.say", ["text": text]) }
  studio.fixture.runtime.useVoiceKey(nil, for: .cloud)
  try studio.export(sentences("Eins."))
  for _ in four { release.signal() }
  #expect(await eventually { !studio.fixture.shoots.isEmpty })
  studio.fixture.shoots.first?.end(nil)
}

/// The film also wants what the stage has just asked for. When that fails, nobody is left to ask again.
@MainActor @Test func aCancelledFilmDoesNotRepeatAFailedRequestOfTheStage() async throws {
  let google = FakeGoogle()
  let studio = try Studio.speaking(google)
  defer { studio.fixture.close() }
  google.answer(403, after: 0.6)
  let speech = Task {
    try await studio.fixture.call("avatar.say", ["text": "Guten Tag."])["id"] != nil
  }
  #expect(await eventually { google.requests.count == 1 })
  try studio.export(sentences("Guten Tag."))
  try await Task.sleep(for: .milliseconds(100))
  try studio.cancel()
  _ = try await speech.value
  try await Task.sleep(for: .milliseconds(300))
  #expect(google.requests.count == 1)
}

@MainActor @Test func aShortRemarkDoesNotSilenceTheRestOfALongTalk() async throws {
  let google = FakeGoogle()
  let studio = try Studio.speaking(google, limit: small)
  defer { studio.fixture.close() }
  try await open(four, in: studio)
  for text in ["Ach so.", "Moment."] {
    _ = try await studio.fixture.call("avatar.say", ["text": text])
  }
  for _ in 1..<4 {
    try studio.fixture.runtime.execute(["avatar.deck.go", "next"])
    #expect(studio.fixture.sounds.last ?? nil != nil)
  }
  #expect(google.requests.count == 6)
}

/// Without this error the rest of the film would be silent.
@MainActor @Test func aFilmWhoseKeyIsRemovedSaysSo() async throws {
  let google = FakeGoogle()
  let studio = try Studio.speaking(google)
  defer { studio.fixture.close() }
  google.answer(200, after: 0.2)
  try studio.export(sentences((1...30).map { "Satz \($0)." }.joined(separator: " ")))
  #expect(await eventually { !google.requests.isEmpty })
  studio.fixture.runtime.useVoiceKey(nil, for: .cloud)
  #expect(await eventually { studio.has("failed") })
  #expect((try studio.status?["error"] as? String)?.contains("key") == true)
}

/// A long film may hold hundreds of megabytes of speech.
@MainActor @Test func aFilmThatIsOverLetsItsRecordingsGo() async throws {
  let studio = try Studio.speaking(FakeGoogle())
  defer { studio.fixture.close() }
  try studio.export(sentences("Guten Tag."))
  #expect(await eventually { !studio.fixture.shoots.isEmpty })
  weak let voice = studio.fixture.shoots[0].talk.voice
  #expect(voice != nil)
  studio.fixture.shoots.removeFirst().end(nil)
  #expect(await eventually { studio.has("done") })
  #expect(await eventually { voice == nil })
}
