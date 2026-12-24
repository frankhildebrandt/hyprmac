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
  let gate = DispatchSemaphore(value: 0)
  google.answer(403, gate: gate)
  let speech = Task {
    try await studio.fixture.call("avatar.say", ["text": "Guten Tag."])["id"] != nil
  }
  #expect(await eventually { google.requests.count == 1 })
  try studio.export(sentences("Guten Tag."))
  try await Task.sleep(for: .milliseconds(100))
  try studio.cancel()
  try await Task.sleep(for: .milliseconds(300))
  gate.signal()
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
  let gate = DispatchSemaphore(value: 0)
  google.answer(200, gate: gate)
  try studio.export(sentences((1...30).map { "Satz \($0)." }.joined(separator: " ")))
  #expect(await eventually { !google.requests.isEmpty })
  studio.fixture.runtime.useVoiceKey(nil, for: .cloud)
  for _ in 1...30 { gate.signal() }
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

/// Only two sentences are listened to at once, so the others would keep their recordings for a long time.
@MainActor @Test func theRecordingsOfACancelledFilmDoNotWaitForTheirWords() async throws {
  let google = FakeGoogle()
  let release = DispatchSemaphore(value: 0)
  let hearings = Mutex(0)
  let studio = try Studio.speaking(google, limit: small) { _, _ in
    hearings.withLock { $0 += 1 }
    release.wait()
    return []
  }
  defer { studio.fixture.close() }
  try studio.export(sentences(four.joined(separator: " ")))
  #expect(await eventually { hearings.withLock(\.self) == 2 && google.requests.count == 4 })
  try await Task.sleep(for: .milliseconds(100))
  try studio.cancel()
  try await Task.sleep(for: .milliseconds(300))
  for text in four { _ = try await studio.fixture.call("avatar.say", ["text": text]) }
  #expect(google.requests.count > 4, "the oldest recordings made room")
  for _ in 0..<10 { release.signal() }
}

/// What nobody has listened to because of the cancelled film is still missing.
@MainActor @Test func theNextFilmStillGetsTheWordsThatACancelledOneLeftOut() async throws {
  let google = FakeGoogle()
  let release = DispatchSemaphore(value: 0)
  let hearings = Mutex(0)
  let studio = try Studio.speaking(google) { _, _ in
    hearings.withLock { $0 += 1 }
    release.wait()
    return []
  }
  defer { studio.fixture.close() }
  let talk = sentences(four.joined(separator: " "))
  try studio.export(talk)
  #expect(await eventually { hearings.withLock(\.self) == 2 && google.requests.count == 4 })
  try await Task.sleep(for: .milliseconds(100))
  try studio.cancel()
  try await Task.sleep(for: .milliseconds(300))
  for _ in 0..<2 { release.signal() }
  try await Task.sleep(for: .milliseconds(200))
  #expect(hearings.withLock(\.self) == 2, "nobody needs the other words")
  for _ in 0..<2 { release.signal() }
  try studio.export(talk)
  #expect(await eventually { !studio.fixture.shoots.isEmpty })
  #expect(hearings.withLock(\.self) == 4 && google.requests.count == 4)
  studio.fixture.shoots.first?.end(nil)
}

/// The answer to the wrong key arrives when the right one is already there.
@MainActor @Test(arguments: [true, false])
func theFailureOfAnOldKeyDoesNotCountForTheNewOne(_ isFilm: Bool) async throws {
  let google = FakeGoogle()
  let studio = try Studio.speaking(google)
  defer { studio.fixture.close() }
  let gate = DispatchSemaphore(value: 0)
  google.answer(403, gate: gate)
  try studio.export(sentences("Guten Tag."))
  #expect(await eventually { google.requests.count == 1 })
  try studio.cancel()
  google.answer(200)
  studio.fixture.runtime.useVoiceKey("right", for: .cloud)
  DispatchQueue.global().asyncAfter(deadline: .now() + 0.3) { gate.signal() }
  if isFilm {
    try studio.export(sentences("Guten Tag."))
    #expect(await eventually { !studio.fixture.shoots.isEmpty || studio.has("failed") })
    #expect(studio.fixture.shoots.first?.talk.script().sound.parts.count == 1)
    studio.fixture.shoots.first?.end(nil)
  } else {
    _ = try await studio.fixture.call("avatar.say", ["text": "Guten Tag."])
    #expect(studio.fixture.sounds.last ?? nil != nil)
  }
  #expect(google.keys == ["secret", "right"])
}

@MainActor @Test func aClosedTalkMakesRoom() async throws {
  let google = FakeGoogle()
  let studio = try Studio.speaking(google, limit: small)
  defer { studio.fixture.close() }
  try await open(four, in: studio)
  try studio.fixture.runtime.execute(["avatar.deck.close"])
  for text in four { _ = try await studio.fixture.call("avatar.say", ["text": text]) }
  #expect(google.requests.count > 4)
}

/// The film would end without an error, but half of it would be silent.
@MainActor @Test func aFilmNoticesThatItsKeyWentBeforeItBegan() async throws {
  let studio = try Studio.speaking(FakeGoogle())
  defer { studio.fixture.close() }
  _ = try await studio.fixture.call("avatar.say", ["text": "Eins."])
  try studio.export(sentences("Eins. Zwei."))
  studio.fixture.runtime.useVoiceKey(nil, for: .cloud)
  #expect(await eventually { studio.has("failed") || !studio.fixture.shoots.isEmpty })
  #expect((try studio.status?["error"] as? String)?.contains("key") == true)
}
