import Foundation
import HyprAvatarControl
import HyprIPC
import Synchronization
import Testing

@testable import HyprAvatarApp

/// A running app that films into its own folder. The camera waits until the test lets it go on.
@MainActor private final class Studio {
  let fixture: RuntimeFixture
  let file: String
  private let folder: URL

  init(
    google: FakeGoogle = FakeGoogle(), config: String? = nil,
    listen: @escaping VoiceDesk.Listener = { _, _ in [] }
  ) throws {
    fixture = try RuntimeFixture(config: config, google: google, listen: listen)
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

/// A running app with a voice, and a talk of one sentence for each slide.
@MainActor private func speaking(
  _ google: FakeGoogle, listen: @escaping VoiceDesk.Listener = { _, _ in [] }
) throws -> Studio {
  let studio = try Studio(
    google: google, config: #"option("voice", "de-DE-Chirp3-HD-Kore")"#, listen: listen)
  studio.fixture.runtime.useVoiceKey("secret", for: .cloud)
  return studio
}

private func talk(_ sentences: String...) -> Message {
  ["deck": ["slides": sentences.map { ["card": ["title": "a"], "say": $0] as Message }]]
}

@MainActor @Test func anotherVoiceOnTheStageDoesNotChangeTheFilm() async throws {
  let google = FakeGoogle()
  let studio = try speaking(google)
  defer { studio.fixture.close() }
  google.answer(200, after: 0.2)
  try studio.export(talk("Guten Tag."))
  try studio.fixture.runtime.execute(["avatar.voice.set", #"{"voice":"Puck"}"#])
  #expect(await eventually { !studio.fixture.shoots.isEmpty })
  let film = studio.fixture.shoots[0].talk
  #expect(film.script().sound.parts.count == 1)
  #expect(google.voices == ["de-DE-Chirp3-HD-Kore"])
  try studio.fixture.runtime.execute(["avatar.voice.set", #"{"model":"gemini-3.8-flash-tts"}"#])
  #expect(film.script().sound.parts.count == 1)
  studio.fixture.shoots[0].end(nil)
}

/// Every sentence costs money, so the stage and a film share what one of them already has.
@MainActor @Test func aFilmAndTheStageSpeakEverySentenceOnlyOnce() async throws {
  let google = FakeGoogle()
  let studio = try speaking(google)
  defer { studio.fixture.close() }
  google.answer(200, after: 0.2)
  let deck = try Wire.encode(["slides": [["card": ["title": "a"], "say": "Guten Tag."]]])
  try studio.fixture.runtime.execute(["avatar.deck.open", deck])
  studio.fixture.runtime.useVoiceKey("secret", for: .cloud)
  try studio.fixture.runtime.execute(["avatar.film.export", Wire.encode(["file": studio.file])])
  #expect(await eventually { !studio.fixture.shoots.isEmpty })
  studio.fixture.shoots[0].end(nil)
  #expect(await eventually { studio.has("done") })
  try studio.export(talk("Auf Wiedersehen.").merging(["replace": true]) { $1 })
  #expect(await eventually { studio.fixture.shoots.count == 2 })
  _ = try await studio.fixture.call("avatar.say", ["text": "Auf Wiedersehen."])
  #expect(google.texts == ["Auf Wiedersehen.", "Guten Tag."])
  studio.fixture.shoots[1].end(nil)
}

/// macOS may still listen to a sentence that the stage already speaks.
@MainActor @Test func aFilmWaitsForTheWordTimesOfTheStage() async throws {
  let hearings = Mutex(0)
  let studio = try speaking(FakeGoogle()) { _, _ in
    hearings.withLock { $0 += 1 }
    Thread.sleep(forTimeInterval: 0.9)
    return [
      HeardWord(text: "guten", span: Span(start: 0, end: 0.7)),
      HeardWord(text: "tag", span: Span(start: 0.7, end: 1)),
    ]
  }
  defer { studio.fixture.close() }
  _ = try await studio.fixture.call("avatar.say", ["text": "Guten Tag."])
  try studio.export(talk("Guten Tag."))
  #expect(await eventually { !studio.fixture.shoots.isEmpty })
  #expect(studio.fixture.shoots[0].talk.voice.words["Guten Tag."]?.map(\.start) == [0, 0.7])
  #expect(hearings.withLock(\.self) == 1)
  studio.fixture.shoots[0].end(nil)
}

@MainActor @Test func aCancelledFilmAsksForNoFurtherSentences() async throws {
  let google = FakeGoogle()
  let studio = try speaking(google)
  defer { studio.fixture.close() }
  google.answer(200, after: 0.2)
  try studio.export(talk((1...60).map { "Satz \($0)." }.joined(separator: " ")))
  #expect(await eventually { !google.requests.isEmpty })
  try studio.fixture.runtime.execute(["avatar.film.cancel"])
  try await Task.sleep(for: .milliseconds(700))
  #expect(google.requests.count < 20)
}

/// macOS may still ask whether the app can read the key. Without an answer the film would be silent.
@MainActor @Test func aFilmWaitsUntilTheKeyMayBeRead() async throws {
  let studio = try speaking(FakeGoogle())
  defer { studio.fixture.close() }
  let runtime = studio.fixture.runtime
  runtime.useVoiceKey(.requested, for: .cloud)
  try studio.export(talk("Guten Tag."))
  try await Task.sleep(for: .milliseconds(500))
  #expect(studio.fixture.shoots.isEmpty && studio.has("running"))
  runtime.useVoiceKey("secret", for: .cloud)
  #expect(await eventually { !studio.fixture.shoots.isEmpty })
  let shoot = try #require(studio.fixture.shoots.first)
  #expect(shoot.talk.script().sound.parts.count == 1)
  shoot.end(nil)
}

@MainActor @Test func aFilmWithoutWordsNeedsNoKey() async throws {
  let studio = try speaking(FakeGoogle())
  defer { studio.fixture.close() }
  studio.fixture.runtime.useVoiceKey(.requested, for: .cloud)
  try studio.export()
  #expect(await eventually { !studio.fixture.shoots.isEmpty })
  studio.fixture.shoots.first?.end(nil)
}

@MainActor @Test func aKeyThatCannotBeReadEndsTheFilmWithItsReason() async throws {
  let studio = try speaking(FakeGoogle())
  defer { studio.fixture.close() }
  studio.fixture.runtime.useVoiceKey(.requested, for: .cloud)
  try studio.export(talk("Guten Tag."))
  studio.fixture.runtime.useVoiceKey(.unreadable("Keychain: denied"), for: .cloud)
  #expect(await eventually { studio.has("failed") || !studio.fixture.shoots.isEmpty })
  #expect(try studio.status?["error"] as? String == "Keychain: denied")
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

@MainActor @Test(arguments: ["", #","projection":"tiles""#])
func theFilmRepeatsTheLiveOpeningAfterEarlierDisplays(_ choice: String) async throws {
  let studio = try Studio()
  defer { studio.fixture.close() }
  let runtime = studio.fixture.runtime
  try runtime.execute([
    "avatar.display.set", #"{"card":{"title":"Before"},"side":"right","projection":"scan"}"#,
  ])
  let deck =
    #"{"side":"right","slides":[{"card":{"title":"One"}\#(choice)},{"side":"left","card":{"title":"Two"}}]}"#
  try runtime.execute(["avatar.deck.open", deck])
  let start = studio.fixture.shown.last?.display?.projection
  try runtime.execute(["avatar.deck.go", "next"])
  let second = studio.fixture.shown.last?.display?.projection
  #expect([start, second] == [.scan, .tiles])
  try runtime.execute(["avatar.film.export", Wire.encode(["file": studio.file])])
  #expect(await eventually { !studio.fixture.shoots.isEmpty })
  let shoot = try #require(studio.fixture.shoots.first)
  defer { shoot.end(nil) }
  let cues = shoot.talk.script().cues
  let styles = cues.map { ($0.state["display"] as? Message)?["projection"] as? String }
  #expect(styles == [start?.rawValue, second?.rawValue])
}

@MainActor @Test func anIndependentFilmIgnoresTheOpenTalkAndHonoursItsOwnStartSlide() async throws {
  let studio = try Studio()
  defer { studio.fixture.close() }
  try studio.fixture.runtime.execute([
    "avatar.deck.open", #"{"projection":"tiles","slides":[{"card":{"title":"Live"}}]}"#,
  ])
  let plan: Message = [
    "slide": 2,
    "slides": [
      ["card": ["title": "Skipped"], "projection": "line"],
      ["card": ["title": "A"], "side": "right"],
      ["card": ["title": "B"], "side": "left"],
    ],
  ]
  try studio.export(["deck": plan])
  #expect(await eventually { !studio.fixture.shoots.isEmpty })
  let shoot = try #require(studio.fixture.shoots.first)
  defer { shoot.end(nil) }
  let styles = shoot.talk.script().cues.map {
    ($0.state["display"] as? Message)?["projection"] as? String
  }
  #expect(styles == ["unfold", "scan"])
}

@MainActor @Test func aLateLiveStartDoesNotOverrideTheOpeningOfTheWholeFilm() async throws {
  let studio = try Studio()
  defer { studio.fixture.close() }
  let deck =
    #"{"slide":3,"slides":[{"card":{"title":"A"}},{"card":{"title":"B"}},{"projection":"tiles","card":{"title":"C"}}]}"#
  try studio.fixture.runtime.execute(["avatar.deck.open", deck])
  #expect(studio.fixture.shown.last?.display?.projection == .tiles)
  try studio.fixture.runtime.execute(["avatar.film.export", Wire.encode(["file": studio.file])])
  #expect(await eventually { !studio.fixture.shoots.isEmpty })
  let shoot = try #require(studio.fixture.shoots.first)
  defer { shoot.end(nil) }
  let first = try #require(shoot.talk.script().cues.first?.state["display"] as? Message)
  #expect(first["projection"] as? String == "unfold")
}
