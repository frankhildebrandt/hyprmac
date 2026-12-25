import CoreMedia
import Foundation
import HyprAvatarControl
import HyprIPC
import Testing

@testable import HyprAvatarApp

@MainActor @Test func aRecordingBecomesAFigureWithoutAQuestion() async throws {
  let fixture = try RuntimeFixture(mask: person(in: bust))
  defer { fixture.close() }
  try fixture.runtime.start()
  let movie = try fixture.file("My talk.mov", redThenBlue)
  let reply = try await fixture.importTake(["file": movie])
  #expect(reply["addon"] as? String == "my-talk")
  #expect(fixture.take?["error"] == nil && fixture.take?["state"] as? String == "done")
  #expect(fixture.take?["progress"] as? Double == 1 && fixture.questions.isEmpty)
  #expect(fixture.shown.last?.notices?.last?.text == "My talk")
  #expect(fixture.shown.last?.figure == .axo)
  try fixture.runtime.execute(["avatar.use", "my-talk"])
  try fixture.runtime.execute(["avatar.addon.call", "my-talk", "play", "{}"])
  try fixture.runtime.execute([
    "avatar.addon.call", "my-talk", "look", #"{"style":"hologram"}"#,
  ])
  #expect(fixture.shown.last?.figure.calls?["play"]?.serial == 1)
}

@MainActor @Test func theClipHoldsTheColoursAboveTheMask() async throws {
  let fixture = try RuntimeFixture(mask: person(in: bust))
  defer { fixture.close() }
  try fixture.runtime.start()
  _ = try await fixture.importTake(["file": fixture.file("a.mov", redThenBlue)])
  let clip = try Data(
    contentsOf: fixture.environment.addons.appending(path: "a/" + TakeFolder.clip))
  let line = try #require(clip.firstIndex(of: 10))
  let header = try JSONDecoder().decode(MovieClip.Header.self, from: clip[..<line])
  #expect(header.width == 64 && header.height == 72 && header.samples.count == 20)
  #expect(abs(header.seconds - 2) < 0.1)
}

@MainActor @Test func aRecordingWithoutAnybodyIsAnError() async throws {
  let fixture = try RuntimeFixture()
  defer { fixture.close() }
  try fixture.runtime.start()
  _ = try await fixture.importTake(["file": fixture.file("empty.mov", redThenBlue)])
  #expect(fixture.take?["state"] as? String == "failed")
  #expect(fixture.take?["error"] as? String == "Nobody can be seen in empty.mov")
  #expect(fixture.shown.last?.notices?.last?.kind == .error)
  #expect(try fixture.installed().isEmpty)
}

@MainActor @Test func aRecordingReplacesOnlyAnotherRecording() async throws {
  let fixture = try RuntimeFixture(mask: person(in: bust))
  defer { fixture.close() }
  try fixture.runtime.start()
  try fixture.install("robot", "avatar")
  let movie = try fixture.file("a.mov", redThenBlue)
  #expect(throws: CommandError.self) {
    try fixture.runtime.execute([
      "avatar.take.import", Wire.encode(["file": movie, "id": "robot"]),
    ])
  }
  _ = try await fixture.importTake(["file": movie, "id": "talk"])
  try fixture.runtime.execute(["avatar.use", "talk"])
  let first = fixture.shown.last?.figure.source
  _ = try await fixture.importTake(["file": movie, "id": "talk", "name": "Again"])
  #expect(fixture.shown.last?.figure.source != first)
  #expect(try await fixture.importTake(["file": movie])["addon"] as? String == "a")
  #expect(try await fixture.importTake(["file": movie])["addon"] as? String == "a-2")
}

@MainActor @Test func oneRecordingAtATimeAndOnlyAMovie() async throws {
  let fixture = try RuntimeFixture(mask: person(in: bust))
  defer { fixture.close() }
  try fixture.runtime.start()
  let start = ["avatar.take.import", try Wire.encode(["file": fixture.file("a.mov", redThenBlue)])]
  let text = ["avatar.take.import", try Wire.encode(["file": fixture.file("a.txt", Data())])]
  #expect(throws: CommandError.self) { try fixture.runtime.execute(text) }
  try fixture.runtime.execute(start)
  #expect(throws: CommandError.self) { try fixture.runtime.execute(start) }
  #expect(await eventually { fixture.take?["state"] as? String == "done" })
}

@Test func aFastRecordingIsReadWithThirtyPicturesASecond() async throws {
  let movie = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString + ".mp4")
  defer { try? FileManager.default.removeItem(at: movie) }
  let file = try TakeFile(movie, CGSize(width: 64, height: 64))
  for index in 0..<60 {
    try await file.add(file.blank(), at: CMTime(value: CMTimeValue(index), timescale: 60))
  }
  try await file.finish()
  let source = try await TakeSource(movie)
  var pictures = 0
  while try source.next() != nil { pictures += 1 }
  #expect(pictures == 30)
}
