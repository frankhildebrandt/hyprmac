import Foundation
import HyprAvatarControl
import HyprIPC
import Testing

@testable import HyprAvatarApp

/// A running app that films into its own folder. The camera waits until the test lets it go on.
@MainActor private final class Studio {
  let fixture: RuntimeFixture
  let file: String
  private let folder: URL

  init(google: FakeGoogle = FakeGoogle(), config: String? = nil) throws {
    fixture = try RuntimeFixture(config: config, google: google)
    try fixture.runtime.start()
    folder = fixture.environment.root.appending(path: "films")
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    file = folder.appending(path: "talk.mp4").path
  }

  var files: [String] {
    get throws { try FileManager.default.contentsOfDirectory(atPath: folder.path).sorted() }
  }

  var status: Message? {
    get throws { try fixture.runtime.execute(["avatar.status"])["film"] as? Message }
  }

  func has(_ state: String) -> Bool { (try? status?["state"] as? String) == state }

  @discardableResult func export(_ fields: Message = [:]) throws -> Message {
    let film: Message = ["file": file, "deck": ["slides": [["card": ["title": "a"]]]]]
    return try fixture.runtime.execute([
      "avatar.film.export", Wire.encode(film.merging(fields) { $1 }),
    ])
  }

  func content() throws -> String { try String(contentsOfFile: file, encoding: .utf8) }
}

@MainActor @Test func aFilmIsMadeInTheBackgroundAndAnnounced() async throws {
  let studio = try Studio()
  defer { studio.fixture.close() }
  let reply = try studio.export()
  #expect(reply["accepted"] as? Bool == true && reply["seconds"] as? Double == 6)
  #expect(studio.has("running"))
  #expect(await eventually { !studio.fixture.shoots.isEmpty })
  let shoot = studio.fixture.shoots[0]
  shoot.progress(0.426)
  #expect(try studio.status?["progress"] as? Double == 0.42)
  #expect(try studio.files == [".talk.mp4.partial.mp4"])
  shoot.end(nil)
  #expect(await eventually { studio.has("done") })
  #expect(try studio.files == ["talk.mp4"] && studio.content() == "film")
  #expect(studio.fixture.shown.last?.notices?.first?.kind == .success)
}

@MainActor @Test func slidesAreMadeLikeAFilmButWithoutTheVoice() async throws {
  let google = FakeGoogle()
  let studio = try Studio(google: google, config: #"option("voice", "de-DE-Chirp3-HD-Kore")"#)
  defer { studio.fixture.close() }
  studio.fixture.runtime.useVoiceKey("secret", for: .cloud)
  google.answer(403)
  let deck: Message = [
    "slides": [["card": ["title": "a"], "say": "Hallo."], ["card": ["title": "b"]]]
  ]
  let file = studio.file.replacingOccurrences(of: ".mp4", with: ".pdf")
  let reply = try studio.export(["file": file, "deck": deck])
  #expect(reply["pages"] as? Int == 2 && reply["seconds"] == nil)
  #expect(await eventually { !studio.fixture.shoots.isEmpty })
  #expect(try studio.files == [".talk.pdf.partial.pdf"])
  studio.fixture.shoots[0].end(nil)
  #expect(await eventually { studio.has("done") })
  #expect(try studio.files == ["talk.pdf"])
  #expect(studio.fixture.shown.last?.notices?.first?.title == "The slides are ready")
}

@MainActor @Test func aTalkCanBeCheckedWithoutAFilm() async throws {
  let studio = try Studio()
  defer { studio.fixture.close() }
  let states = studio.fixture.shown.count
  let deck: Message = [
    "slides": [["seconds": 4, "commands": [["avatar.prop.remove", "wheel"]]], ["blank": true]]
  ]
  let reply = try studio.export(["check": true, "deck": deck])
  #expect((reply["problems"] as? [String])?.first?.contains("slide 1") == true)
  #expect(reply["seconds"] as? Double == 10 && reply["file"] == nil)
  #expect(try studio.status == nil && studio.files.isEmpty)
  #expect(studio.fixture.shown.count == states)
}

@MainActor @Test func theLiveStageDoesNotNoticeTheFilm() async throws {
  let studio = try Studio()
  defer { studio.fixture.close() }
  let states = studio.fixture.shown.count
  try studio.export()
  #expect(await eventually { !studio.fixture.shoots.isEmpty })
  #expect(studio.fixture.shown.count == states)
  #expect(studio.fixture.shoots[0].talk.stage.notices == nil)
}

@MainActor @Test func aCancelledFilmLeavesNothingBehind() async throws {
  let studio = try Studio()
  defer { studio.fixture.close() }
  #expect(throws: CommandError.self) { try studio.fixture.runtime.execute(["avatar.film.cancel"]) }
  try studio.export()
  #expect(await eventually { !studio.fixture.shoots.isEmpty })
  try studio.fixture.runtime.execute(["avatar.film.cancel"])
  #expect(studio.has("cancelled"))
  try studio.export()
  #expect(await eventually { studio.fixture.shoots.count == 2 })
  try studio.fixture.runtime.execute(["avatar.film.cancel"])
  #expect(await eventually { (try? studio.files) == [] })
  #expect(studio.fixture.shown.last?.notices == nil)
}

@MainActor @Test func aFailureIsNamedInTheStatusAndOnTheStage() async throws {
  let studio = try Studio()
  defer { studio.fixture.close() }
  try studio.export()
  #expect(await eventually { !studio.fixture.shoots.isEmpty })
  studio.fixture.shoots[0].end(CommandError("The disk is full"))
  #expect(await eventually { studio.has("failed") })
  #expect(try studio.status?["error"] as? String == "The disk is full" && studio.files.isEmpty)
  let notice = studio.fixture.shown.last?.notices?.first
  #expect(notice?.kind == .error && notice?.text == "The disk is full")
}

/// The menu cannot show an error itself.
@MainActor @Test func aFilmFromTheMenuThatCannotBeginSaysSoOnTheStage() async throws {
  let studio = try Studio()
  defer { studio.fixture.close() }
  studio.fixture.runtime.run(["avatar.film.export", try Wire.encode(["file": studio.file])])
  #expect(await eventually { studio.fixture.shown.last?.notices?.first?.kind == .error })
  #expect(studio.fixture.shown.last?.notices?.first?.text?.contains("There is no talk") == true)
}

@MainActor @Test func anExistingFileIsOnlyReplacedOnRequest() async throws {
  let studio = try Studio()
  defer { studio.fixture.close() }
  try "old".write(toFile: studio.file, atomically: true, encoding: .utf8)
  #expect(throws: CommandError.self) { try studio.export() }
  #expect(throws: CommandError.self) { try studio.export(["file": "/nowhere/talk.mp4"]) }
  try studio.export(["replace": true])
  #expect(await eventually { !studio.fixture.shoots.isEmpty })
  #expect(try studio.content() == "old")
  studio.fixture.shoots[0].end(nil)
  #expect(await eventually { studio.has("done") })
  #expect(try studio.content() == "film" && studio.files == ["talk.mp4"])
}

@MainActor @Test func onlyOneFilmIsMadeAtATime() async throws {
  let studio = try Studio()
  defer { studio.fixture.close() }
  try studio.export()
  #expect(throws: CommandError.self) { try studio.export(["file": studio.file + "2.mp4"]) }
}

@MainActor @Test func theOpenTalkIsFilmedAndNeedsToBeThere() async throws {
  let studio = try Studio()
  defer { studio.fixture.close() }
  let film = ["avatar.film.export", try Wire.encode(["file": studio.file])]
  #expect(throws: CommandError.self) { try studio.fixture.runtime.execute(film) }
  let deck = #"{"slides":[{"card":{"title":"a"}},{"card":{"title":"b"}}]}"#
  try studio.fixture.runtime.execute(["avatar.deck.open", deck])
  try studio.fixture.runtime.execute(["avatar.deck.go", "last"])
  #expect(try studio.fixture.runtime.execute(film)["seconds"] as? Double == 11)
  #expect(await eventually { !studio.fixture.shoots.isEmpty })
  #expect(studio.fixture.shoots[0].talk.deck.index == 0)
}

/// Another picture on the live stage does not take away what the film still shows.
@MainActor @Test func theFilmKeepsItsPictures() async throws {
  let studio = try Studio()
  defer { studio.fixture.close() }
  let picture = studio.fixture.environment.root.appending(path: "a.png")
  try onePixel.write(to: picture)
  try studio.export(["deck": ["slides": [["file": picture.path]]]])
  let source = try #require(await studio.source())
  try studio.fixture.runtime.execute(["avatar.light", "night"])
  let copy = studio.fixture.environment.root.appending(path: source).path
  #expect(FileManager.default.fileExists(atPath: copy))
  studio.fixture.shoots[0].end(nil)
  #expect(await eventually { studio.has("done") })
  try studio.fixture.runtime.execute(["avatar.light", "day"])
  #expect(!FileManager.default.fileExists(atPath: copy))
}

@MainActor @Test func aFilmWaitsForTheVoiceAndNamesItsFailure() async throws {
  let google = FakeGoogle()
  let studio = try Studio(google: google, config: #"option("voice", "de-DE-Chirp3-HD-Kore")"#)
  defer { studio.fixture.close() }
  studio.fixture.runtime.useVoiceKey("secret", for: .cloud)
  google.answer(200, after: 0.3)
  let deck: Message = ["slides": [["card": ["title": "a"], "say": "Guten Tag."]]]
  try studio.export(["deck": deck])
  #expect(studio.has("running") && studio.fixture.shoots.isEmpty)
  #expect(await eventually { !studio.fixture.shoots.isEmpty })
  #expect(studio.fixture.shoots[0].talk.script().sound.parts.count == 1)
  studio.fixture.shoots[0].end(nil)
  #expect(await eventually { studio.has("done") })
  google.answer(403)
  let other: Message = ["slides": [["card": ["title": "a"], "say": "Auf Wiedersehen."]]]
  try studio.export(["deck": other, "replace": true])
  #expect(await eventually { studio.has("failed") })
  #expect(try studio.status?["error"] as? String == "Google: API key not valid.")
}

/// Without a network an answer can come before the film looks for it the first time.
@MainActor @Test func aVoiceThatFailsAtOnceNeverLeadsToASilentFilm() async throws {
  let google = FakeGoogle()
  google.answer(403)
  let talks = try (0..<300).map { _ in
    try talk(#"{"slides":[{"card":{"title":"a"},"say":"Hallo."}]}"#, google)
  }
  let waits = talks.map { talk in Task { try await talk.waitForVoice() } }
  for wait in waits { await #expect(throws: CommandError.self) { try await wait.value } }
}

extension Studio {
  fileprivate func source() async -> String? {
    _ = await eventually { !self.fixture.shoots.isEmpty }
    return fixture.shoots.first?.talk.deck.pictures.first
  }
}

private let onePixel = Data(
  base64Encoded:
    "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg=="
)!
