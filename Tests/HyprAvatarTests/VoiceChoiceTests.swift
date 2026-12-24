import Foundation
import HyprAvatarControl
import HyprIPC
import Testing

@testable import HyprAvatarApp

private let gemini = #"{"model":"gemini-3.8-flash-tts","voice":"Puck","style":"ruhig"}"#

@Test func aChoiceKeepsWhatItDoesNotName() throws {
  let kore = try Voice("de-DE-Chirp3-HD-Kore")
  let puck = try VoicePatch(gemini).applied(to: kore)
  #expect(puck.model == .flash && puck.speaker == "Puck" && puck.style == "ruhig")
  #expect(puck.language == "de-DE")
  let french = try VoicePatch(#"{"language":"fr-FR","style":""}"#).applied(to: puck)
  #expect(french.model == .flash && french.speaker == "Puck")
  #expect(french.language == "fr-FR" && french.style == nil)
}

/// Other voices of Google Cloud have letters instead of names.
@Test func anotherModelReplacesAVoiceThatItDoesNotHave() throws {
  let other = try Voice("de-DE-Neural2-B")
  let voice = try VoicePatch(#"{"model":"gemini-3.8-flash-lite-tts"}"#).applied(to: other)
  #expect(voice.speaker == "Kore" && voice.language == "de-DE")
  #expect(try VoicePatch(#"{"voice":"Puck"}"#).applied(to: other).model == .chirp)
  let austrian = try VoicePatch(#"{"language":"de-AT"}"#).applied(to: other)
  #expect(austrian.speaker == "B" && austrian.model == other.model)
}

@Test(arguments: [
  "{}", #"{"model":"gpt"}"#, #"{"voice":"Frank"}"#, #"{"language":"German"}"#, #"{"speed":2}"#,
  #"{"style":7}"#,
])
func anUnknownChoiceIsRejected(_ choice: String) {
  #expect(throws: CommandError.self) { try AvatarCommand.validated(["avatar.voice.set", choice]) }
}

@Test func aDirectionReachesGeminiBesideTheWords() throws {
  let voice = try VoicePatch(gemini).applied(to: Voice("de-DE-Chirp3-HD-Kore"))
  let lines = Line.all(in: "[flüsternd] Na <sigh> gut. [] Weiter.")
  let request = try voice.request(for: lines[0], key: "secret")
  #expect(
    request.url?.absoluteString == "https://generativelanguage.googleapis.com/v1beta/interactions")
  #expect(request.value(forHTTPHeaderField: "X-Goog-Api-Key") == "secret")
  let expected: NSDictionary = [
    "model": "gemini-3.8-flash-tts", "store": false,
    "input": [
      [
        "type": "user_input",
        "content": [
          [
            "type": "text", "text": "Na <sigh> gut.",
            "annotations": [["type": "speech_metadata", "style": "flüsternd"]],
          ]
        ],
      ]
    ],
    "response_format": ["type": "audio"],
    "generation_config": ["speech_config": [["voice": "Puck", "language": "de-DE"]]],
  ]
  #expect(try body(request) == expected)
  #expect(FakeGoogle.style(try voice.request(for: lines[1], key: "secret")) == "ruhig")
}

@Test func withoutADirectionGeminiSpeaksAsUsual() throws {
  let voice = try VoicePatch(#"{"model":"gemini-3.8-flash-tts"}"#)
    .applied(to: Voice("de-DE-Chirp3-HD-Kore"))
  let request = try voice.request(for: Line.all(in: "Hallo.")[0], key: "secret")
  #expect(FakeGoogle.style(request) == nil)
  #expect(!String(decoding: request.httpBody ?? Data(), as: UTF8.self).contains("annotations"))
}

@Test func chirpGetsOnlyTheWords() throws {
  let line = Line.all(in: "[flüsternd] Na <sigh> gut.")[0]
  let request = try Voice("de-DE-Chirp3-HD-Kore").request(for: line, key: "secret")
  #expect(FakeGoogle.text(request) == "Na gut.")
}

@Test func anAnswerOfGeminiWithoutSoundIsAnError() {
  let answer = Data(#"{"steps":[{"type":"model_output","content":[{"type":"text"}]}]}"#.utf8)
  #expect(throws: CommandError.self) {
    try VoiceService.gemini.recording(from: answer, status: 200)
  }
}

@MainActor @Test func theChosenVoiceSpeaksAndSurvivesARestart() async throws {
  let google = FakeGoogle()
  let fixture = try RuntimeFixture(
    config: #"option("voice", "de-DE-Chirp3-HD-Kore")"#, google: google)
  defer { fixture.close() }
  try fixture.runtime.start()
  fixture.runtime.useVoiceKey("cloud", for: .cloud)
  fixture.runtime.useVoiceKey("gemini", for: .gemini)
  try fixture.runtime.execute(["avatar.voice.set", gemini])
  _ = try await fixture.call("avatar.say", ["text": "[laut] Guten Tag."])
  #expect(google.keys == ["gemini"] && google.requests.compactMap(FakeGoogle.style) == ["laut"])
  #expect(fixture.sounds.last??.isEmpty == false)

  fixture.restart()
  try fixture.runtime.start()
  let voice = try fixture.runtime.execute(["avatar.status"])["voice"] as? Message
  #expect(voice?["model"] as? String == "gemini-3.8-flash-tts")
  #expect(voice?["voice"] as? String == "Puck" && voice?["hasKey"] as? Bool == false)
  try fixture.runtime.execute(["avatar.scene.reset"])
  #expect(fixture.runtime.voice?.model == .chirp)
}

/// Otherwise an edited file would seem to do nothing.
@MainActor @Test func anEditedVoiceInTheConfigurationReplacesTheChoice() throws {
  let fixture = try RuntimeFixture(config: #"option("voice", "de-DE-Chirp3-HD-Kore")"#)
  defer { fixture.close() }
  try fixture.runtime.start()
  try fixture.runtime.execute(["avatar.voice.set", gemini])
  try fixture.runtime.execute(["avatar.reload"])
  #expect(fixture.runtime.voice?.speaker == "Puck")
  try fixture.write(#"option("voice", "de-DE-Chirp3-HD-Zephyr")"#)
  try fixture.runtime.execute(["avatar.reload"])
  #expect(fixture.runtime.voice?.speaker == "Zephyr")
}

@MainActor @Test func aTalkIsSpokenAnewByAnotherVoice() async throws {
  let google = FakeGoogle()
  let fixture = try RuntimeFixture(
    config: #"option("voice", "de-DE-Chirp3-HD-Kore")"#, google: google)
  defer { fixture.close() }
  try fixture.runtime.start()
  fixture.runtime.useVoiceKey("cloud", for: .cloud)
  let deck: Message = ["slides": [["card": ["title": "a"], "say": "Guten Tag."]]]
  _ = try await fixture.call("avatar.deck.open", ["deck": deck])
  try fixture.runtime.execute(["avatar.voice.set", #"{"voice":"Puck"}"#])
  #expect(await eventually { google.requests.count == 2 })
}

@MainActor @Test func theReplyTellsWhenNobodyFollowsTheDirections() throws {
  let fixture = try RuntimeFixture(config: #"option("voice", "de-DE-Chirp3-HD-Kore")"#)
  defer { fixture.close() }
  try fixture.runtime.start()
  #expect(try fixture.runtime.execute(["avatar.say", "[laut] Hallo."])["note"] != nil)
  #expect(try fixture.runtime.execute(["avatar.say", "Hallo."])["note"] == nil)
  try fixture.runtime.execute(["avatar.voice.set", gemini])
  #expect(try fixture.runtime.execute(["avatar.say", "[laut] Hallo."])["note"] == nil)
}

@MainActor @Test func theListNamesEveryChoice() throws {
  let fixture = try RuntimeFixture()
  defer { fixture.close() }
  try fixture.runtime.start()
  let list = try fixture.runtime.execute(["avatar.voice.list"])
  let models = try #require(list["models"] as? [Message])
  #expect(models.compactMap { $0["model"] as? String } == VoiceModel.offered.map(\.rawValue))
  #expect((list["voices"] as? [Message])?.count == 30)
  let languages = try #require(list["languages"] as? [String])
  #expect(languages.contains("de-DE"))
  for language in languages {
    _ = try VoicePatch(#"{"language":"\#(language)"}"#)
  }
}

@MainActor @Test func theConfigurationChoosesModelVoiceLanguageAndStyle() throws {
  let voice = try AvatarSettings.read(
    from: """
      voice({ model = "gemini-3.8-flash-tts", voice = "Puck", language = "en-GB", style = "calm" })
      """
  ).voice
  #expect(voice?.model == .flash && voice?.speaker == "Puck")
  #expect(voice?.language == "en-GB" && voice?.style == "calm")
  #expect(throws: CommandError.self) {
    try AvatarSettings.read(from: #"voice({ model = "gpt" })"#)
  }
  let off = "voice({ voice = \"Puck\" })\noption(\"voice\", \"off\")"
  #expect(try AvatarSettings.read(from: off).voice == nil)
}

@MainActor @Test func everyServiceUsesItsOwnKey() async throws {
  let google = FakeGoogle()
  let config = """
    option("voice", "de-DE-Chirp3-HD-Kore")
    option("voice_key", "cloud")
    option("gemini_key", "AQ.gemini")
    """
  let fixture = try RuntimeFixture(config: config, google: google)
  defer { fixture.close() }
  try fixture.runtime.start()
  _ = try await fixture.call("avatar.say", ["text": "Eins."])
  try fixture.runtime.execute(["avatar.voice.set", gemini])
  _ = try await fixture.call("avatar.say", ["text": "Eins."])
  #expect(google.keys == ["cloud", "AQ.gemini"])
  #expect(try !Wire.encode(fixture.runtime.execute(["avatar.status"])).contains("AQ."))
}

private func body(_ request: URLRequest) throws -> NSDictionary? {
  try JSONSerialization.jsonObject(with: #require(request.httpBody)) as? NSDictionary
}
