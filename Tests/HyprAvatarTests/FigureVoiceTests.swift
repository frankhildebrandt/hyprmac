import Foundation
import HyprAvatarControl
import HyprIPC
import Testing

@testable import HyprAvatarApp

/// Axo speaks as Kore, like everybody without an own voice. The captain speaks as Puck.
private let cast = """
  option("voice", "de-DE-Chirp3-HD-Kore")
  voice({ figure = "captain", voice = "Puck" })
  """
private let kore = "de-DE-Chirp3-HD-Kore"
private let puck = "de-DE-Chirp3-HD-Puck"

/// The captain takes over on the second slide.
@MainActor private let dialogue: Message = [
  "slides": [
    ["card": ["title": "a"], "say": "Ahoi."],
    ["card": ["title": "b"], "say": "Ahoi.", "commands": [["avatar.use", "captain"]]],
    ["card": ["title": "c"], "say": "Volle Fahrt."],
  ]
]

@MainActor private func ship(_ google: FakeGoogle, _ config: String = cast) throws -> RuntimeFixture
{
  let fixture = try RuntimeFixture(config: config, google: google)
  try fixture.runtime.start()
  try fixture.install("captain", "avatar")
  fixture.runtime.useVoiceKey("secret", for: .cloud)
  return fixture
}

/// The voice and the words of every request.
private func spoken(_ google: FakeGoogle) -> [String] {
  google.requests.map { (FakeGoogle.voice($0) ?? "") + ": " + (FakeGoogle.text($0) ?? "") }.sorted()
}

@MainActor @Test func everyFigureSpeaksWithItsOwnVoice() async throws {
  let google = FakeGoogle()
  let fixture = try ship(google)
  defer { fixture.close() }
  _ = try await fixture.call("avatar.say", ["text": "Ahoi."])
  try fixture.runtime.execute(["avatar.use", "captain"])
  _ = try await fixture.call("avatar.say", ["text": "Ahoi."])
  #expect(spoken(google) == [kore + ": Ahoi.", puck + ": Ahoi."])
  let voice = try fixture.runtime.execute(["avatar.status"])["voice"] as? Message
  #expect(voice?["figure"] as? String == "captain" && voice?["voice"] as? String == "Puck")
}

@MainActor @Test func aChosenVoiceBelongsToItsFigureAlsoAfterARestart() throws {
  let fixture = try ship(FakeGoogle())
  defer { fixture.close() }
  try fixture.runtime.execute(["avatar.voice.set", #"{"voice":"Zephyr"}"#])
  try fixture.runtime.execute(["avatar.voice.set", #"{"figure":"captain","voice":"Fenrir"}"#])
  #expect(fixture.runtime.voice?.speaker == "Zephyr")
  try fixture.runtime.execute(["avatar.use", "captain"])
  #expect(fixture.runtime.voice?.speaker == "Fenrir")
  let gemini = #"{"figure":"axo","model":"gemini-3.8-flash-tts"}"#
  let reply = try fixture.runtime.execute(["avatar.voice.set", gemini])["voice"] as? Message
  #expect(reply?["figure"] as? String == "axo" && reply?["hasKey"] as? Bool == false)
  fixture.restart()
  try fixture.runtime.start()
  #expect(fixture.runtime.voice?.speaker == "Fenrir")
  try fixture.runtime.execute(["avatar.use", "axo"])
  #expect(fixture.runtime.voice?.speaker == "Zephyr")
  #expect(throws: CommandError.self) {
    try fixture.runtime.execute(["avatar.voice.set", #"{"figure":"nobody","voice":"Puck"}"#])
  }
}

/// Only the edited voice replaces the choice for its figure.
@MainActor @Test func anEditedVoiceOfOneFigureLeavesTheOthersAlone() throws {
  let fixture = try ship(FakeGoogle())
  defer { fixture.close() }
  try fixture.runtime.execute(["avatar.voice.set", #"{"voice":"Zephyr"}"#])
  try fixture.runtime.execute(["avatar.voice.set", #"{"figure":"captain","voice":"Fenrir"}"#])
  try fixture.write(cast.replacing("Puck", with: "Charon"))
  try fixture.runtime.execute(["avatar.reload"])
  #expect(fixture.runtime.voice?.speaker == "Zephyr")
  try fixture.runtime.execute(["avatar.use", "captain"])
  #expect(fixture.runtime.voice?.speaker == "Charon")
}

@MainActor @Test func aTalkKnowsWhoSpeaksOnEverySlide() async throws {
  let google = FakeGoogle()
  let fixture = try ship(google)
  defer { fixture.close() }
  _ = try await fixture.call("avatar.deck.open", ["deck": dialogue])
  #expect(spoken(google) == [kore + ": Ahoi.", puck + ": Ahoi.", puck + ": Volle Fahrt."])
  for _ in 0..<2 {
    try fixture.runtime.execute(["avatar.deck.go", "next"])
    #expect(fixture.runtime.voice?.speaker == "Puck")
    #expect(fixture.sounds.last ?? nil != nil)
  }
  #expect(fixture.shown.last?.speech?.seconds == 1.2)
  try fixture.runtime.execute(["avatar.deck.close"])
  #expect(fixture.runtime.voice?.speaker == "Kore")
  _ = try await fixture.call("avatar.deck.open", ["deck": dialogue])
  #expect(google.requests.count == 3, "every sentence is spoken only once")
}

/// Somebody changes the figure by hand, or opens another talk while a slide has put the captain on the stage.
@MainActor @Test func aTalkGoesOnWithTheFigureThatIsReallyThere() async throws {
  let google = FakeGoogle()
  let fixture = try ship(google)
  defer { fixture.close() }
  let deck: Message = ["slides": [["say": "Eins."], ["say": "Zwei."]]]
  _ = try await fixture.call("avatar.deck.open", ["deck": deck])
  try fixture.runtime.execute(["avatar.use", "captain"])
  #expect(await eventually { spoken(google).contains(puck + ": Zwei.") })
  try fixture.runtime.execute(["avatar.use", "axo"])
  _ = try await fixture.call("avatar.deck.open", ["deck": dialogue])
  try fixture.runtime.execute(["avatar.deck.go", "last"])
  #expect(fixture.runtime.voice?.speaker == "Puck")
  _ = try await fixture.call("avatar.deck.open", ["deck": ["slides": [["say": "Drei."]]]])
  #expect(spoken(google).contains(kore + ": Drei."))
  #expect(!spoken(google).contains(puck + ": Drei."))
  #expect(fixture.sounds.last ?? nil != nil)
}

@MainActor @Test func theListNamesTheVoiceOfEveryFigure() throws {
  let fixture = try ship(FakeGoogle())
  defer { fixture.close() }
  let list = try fixture.runtime.execute(["avatar.voice.list"])["figures"] as? [String: Message]
  let voices = list?.compactMapValues { $0["voice"] as? String }
  #expect(voices?["axo"] == "Kore" && voices?["captain"] == "Puck")
}

@MainActor @Test func aFilmHearsAllItsFigures() async throws {
  let google = FakeGoogle()
  let fixture = try ship(google)
  defer { fixture.close() }
  let file = fixture.environment.root.appending(path: "talk.mp4").path
  try fixture.runtime.execute([
    "avatar.film.export", Wire.encode(["file": file, "deck": dialogue]),
  ])
  #expect(await eventually { !fixture.shoots.isEmpty })
  let shoot = try #require(fixture.shoots.first)
  #expect(shoot.talk.script().sound.parts.count == 3 && google.requests.count == 3)
  shoot.end(nil)
}

/// Otherwise the film would wait forever or half of it would be silent.
@MainActor @Test func aFilmNeedsTheKeyOfEveryFigure() async throws {
  let config = cast + "\n" + #"voice({ figure = "axo", model = "gemini-3.8-flash-tts" })"#
  let fixture = try ship(FakeGoogle(), config)
  defer { fixture.close() }
  let file = fixture.environment.root.appending(path: "talk.mp4").path
  try fixture.runtime.execute([
    "avatar.film.export", Wire.encode(["file": file, "deck": dialogue]),
  ])
  func film() -> Message? {
    try? fixture.runtime.execute(["avatar.status"])["film"] as? Message
  }
  #expect(await eventually { film()?["state"] as? String == "failed" })
  #expect((film()?["error"] as? String)?.contains("key") == true)
  #expect(fixture.shoots.isEmpty)
}

@MainActor @Test func aNewVoiceBelongsToTheFigureThatAskedForIt() async throws {
  let sound = FakeSound()
  let gate = DispatchSemaphore(value: 0)
  sound.gate = gate
  let fixture = try RuntimeFixture(config: cast, sound: sound)
  defer { fixture.close() }
  try fixture.runtime.start()
  try fixture.install("captain", "avatar")
  try fixture.runtime.execute(["avatar.use", "captain"])
  try fixture.runtime.execute([
    "avatar.voice.create", #"{"description":"An old captain","sample":"Klar zum Ablegen!"}"#,
  ])
  try fixture.runtime.execute(["avatar.use", "axo"])
  gate.signal()
  #expect(await eventually { fixture.shown.last?.notices?.last?.kind == .success })
  #expect(fixture.runtime.voice?.speaker == "Kore")
  try fixture.runtime.execute(["avatar.use", "captain"])
  #expect(fixture.runtime.voice?.speaker == FakeSound.created)
}

/// Before figures had voices of their own, the scene held only one.
@MainActor @Test func theVoiceOfAnOlderSceneStaysWithItsFigure() throws {
  let fixture = try ship(FakeGoogle())
  defer { fixture.close() }
  try fixture.runtime.execute(["avatar.voice.set", #"{"voice":"Zephyr"}"#])
  fixture.runtime.stop()
  let file = fixture.environment.scene
  var scene = try Wire.decode(String(contentsOf: file, encoding: .utf8))
  scene["voice"] = (scene["voices"] as? Message)?["axo"]
  scene["voices"] = nil
  try Wire.encode(scene).write(to: file, atomically: true, encoding: .utf8)
  fixture.restart()
  try fixture.runtime.start()
  #expect(fixture.runtime.voice?.speaker == "Zephyr")
}

@Test func theConfigurationNamesEveryFigureOnce() throws {
  let settings = try AvatarSettings.read(from: cast)
  #expect(settings.voice(of: "captain")?.speaker == "Puck")
  #expect(settings.voice(of: "axo")?.speaker == "Kore")
  let off = try AvatarSettings.read(from: cast.replacing(kore, with: "off"))
  #expect(off.voice(of: "captain") == nil)
  #expect(throws: CommandError.self) {
    try AvatarSettings.read(from: cast + "\n" + #"voice({ figure = "captain", voice = "Kore" })"#)
  }
  #expect(throws: CommandError.self) { try VoicePatch(#"{"figure":"captain"}"#) }
}
