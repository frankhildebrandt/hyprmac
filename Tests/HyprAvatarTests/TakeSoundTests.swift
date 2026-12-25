import Foundation
import HyprAvatarControl
import HyprIPC
import Testing

@testable import HyprAvatarApp

@MainActor @Test func theSoundKeepsItsTimeInTheMovie() async throws {
  let fixture = try await stageWithSpeaker(hears(""))
  defer { fixture.close() }
  let folder = fixture.environment.addons.appending(path: "speaker")
  let sound = try #require(try TakeSound(in: folder).sound)
  let levels = sound.samples.withUnsafeBytes { Array($0.bindMemory(to: Int16.self)) }
  #expect(abs(sound.seconds - 2) < 0.01)
  #expect(levels[..<23_000].allSatisfy { $0 == 0 })
  #expect(levels[26_000..<90_000].allSatisfy { abs($0 - 8000) < 200 })
}

@MainActor @Test func aClientReadsWhatThePersonSays() async throws {
  let fixture = try await stageWithSpeaker(hears("Guten Tag. Hier spreche ich."))
  defer { fixture.close() }
  let reply = try fixture.runtime.execute(["avatar.take.transcript", "speaker"])
  let sentences = try #require(reply["sentences"] as? [Message])
  #expect(sentences.map { $0["text"] as? String } == ["Guten Tag.", "Hier spreche ich."])
  #expect(sentences.map { $0["start"] as? Double } == [0, 0.5])
  #expect(reply["language"] as? String == "de-DE" && reply["note"] == nil)
  #expect(throws: CommandError.self) {
    try fixture.runtime.execute(["avatar.take.transcript", "axo"])
  }
}

@MainActor @Test func aSilentMovieStillBecomesAFigure() async throws {
  let fixture = try RuntimeFixture(mask: person(in: bust), hear: hears("Never heard"))
  defer { fixture.close() }
  try fixture.runtime.start()
  _ = try await fixture.importTake(["file": fixture.file("a.mov", redThenBlue)])
  let reply = try fixture.runtime.execute(["avatar.take.transcript", "a"])
  #expect((reply["sentences"] as? [Message])?.isEmpty == true)
  #expect(reply["note"] as? String == "The movie has no sound.")
}

@MainActor @Test func aFigureComesWithoutItsWordsIfNobodyUnderstandsThem() async throws {
  let fixture = try await stageWithSpeaker { _, _ in throw CocoaError(.featureUnsupported) }
  defer { fixture.close() }
  let reply = try fixture.runtime.execute(["avatar.take.transcript", "speaker"])
  #expect((reply["note"] as? String)?.contains("de-DE") == true)
}

/// The listener sometimes returns the full stop on its own.
@MainActor @Test func aLoneFullStopBelongsToTheWordBefore() async throws {
  let fixture = try await stageWithSpeaker(hears("Guten Tag . Hallo"))
  defer { fixture.close() }
  let reply = try fixture.runtime.execute(["avatar.take.transcript", "speaker"])
  let sentences = try #require(reply["sentences"] as? [Message])
  #expect(sentences.map { $0["text"] as? String } == ["Guten Tag.", "Hallo"])
}
