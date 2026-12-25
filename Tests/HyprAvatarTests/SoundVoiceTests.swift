import Foundation
import HyprAvatarControl
import HyprIPC
import Testing

@testable import HyprAvatarApp

private let robot = "voice_6b2db6da"
private let choice = #"{"voice":"voice_6b2db6da"}"#

private func ownVoice(_ patch: String = choice) throws -> Voice {
  try VoicePatch(patch).applied(to: Voice("de-DE-Chirp3-HD-Kore"))
}

@Test func anOwnVoiceBringsItsModelAndAnotherSpeakerLeavesIt() throws {
  let voice = try ownVoice()
  #expect(voice.model == .sound && voice.speaker == robot && voice.language == "de-DE")
  #expect(voice.model.followsDirections)
  #expect(try VoicePatch(#"{"style":"calm"}"#).applied(to: voice).model == .sound)
  #expect(
    try VoicePatch(#"{"model":"openai-sound","voice":"voice_x"}"#).applied(to: voice).speaker
      == "voice_x")
  let puck = try VoicePatch(#"{"voice":"Puck"}"#).applied(to: voice)
  #expect(puck.model == .chirp && puck.speaker == "Puck")
  let gemini = try VoicePatch(#"{"model":"gemini-3.8-flash-tts"}"#).applied(to: voice)
  #expect(gemini.model == .flash && gemini.speaker == "Kore")
}

@Test(arguments: [
  #"{"model":"openai-sound"}"#, #"{"model":"openai-sound","voice":"Puck"}"#,
  #"{"model":"Chirp3-HD","voice":"voice_x"}"#, #"{"voice":"voice_"}"#, #"{"voice":"voice_a b"}"#,
])
func aModelAndAVoiceThatDoNotBelongTogetherAreRejected(_ patch: String) {
  #expect(throws: CommandError.self) { try VoicePatch(patch) }
}

@Test func aSentenceForSoundHasItsDirectionsAndItsTime() throws {
  let line = Line.all(in: "[flüsternd] Siehe [1] <sigh> gut.")[0]
  let order = SoundVoice.order(for: line, by: try ownVoice(#"{"voice":"voice_x","style":"calm"}"#))
  let row = try #require((order["transcript"] as? [Message])?.first)
  #expect(order["voice_id"] as? String == "voice_x")
  #expect(row["text"] as? String == "[flüsternd] Siehe (eins) [sigh] gut.")
  let caption = try #require(order["caption"] as? Message)
  #expect(caption["language"] as? String == "German (Germany)")
  #expect((caption["description"] as? String)?.contains("calm") == true)
  let (seconds, end) = (order["seconds"] as? Double, row["end"] as? Double)
  #expect(try #require(seconds) > #require(end))
}

/// The given time decides how fast the voice speaks. Numbers count as the words that they become.
@Test func moreWordsAndNumbersGetMoreTime() throws {
  let voice = try ownVoice()
  func seconds(_ text: String) -> Double {
    SoundVoice.order(for: Line.all(in: text)[0], by: voice)["seconds"] as? Double ?? 0
  }
  #expect(seconds("Ja.") >= 1)
  #expect(seconds("Das Wetter ist heute gut.") > seconds("Ja."))
  #expect(seconds("Es sind 1234567 Euro.") > seconds("Es sind abcdefg Euro."))
  #expect(seconds(String(repeating: "wort ", count: 700)) <= 141)
}

@Test func aStereoRecordingBecomesMonoWithoutItsSilentEnds() throws {
  let rate = 1000
  func frames(_ seconds: Double, _ left: Int16, _ right: Int16) -> Data {
    let frame = [left, right].flatMap { withUnsafeBytes(of: $0.littleEndian, Array.init) }
    return Data((0..<Int(seconds * Double(rate))).flatMap { _ in frame })
  }
  let sound = frames(0.5, 0, 0) + frames(1, 3000, 1000) + frames(0.6, 0, 0)
  let recording = try Recording(wav: FakeSound.wav(sound, channels: 2, rate: rate))
  #expect(abs(recording.seconds - 2.1) < 1e-9)
  let spoken = recording.trimmed
  #expect(spoken.seconds >= 1 && spoken.seconds <= 1.2)
  let middle = spoken.samples.dropFirst(spoken.samples.count / 4 * 2).prefix(2)
  #expect(Array(middle) == withUnsafeBytes(of: Int16(2000).littleEndian, Array.init))
}

@MainActor @Test func theFigureSpeaksWithAnOwnVoiceAndWithoutAKey() async throws {
  let (sound, google) = (FakeSound(), FakeGoogle())
  let fixture = try RuntimeFixture(google: google, sound: sound)
  defer { fixture.close() }
  try fixture.runtime.start()
  try fixture.runtime.execute(["avatar.voice.set", choice])
  _ = try await fixture.call("avatar.say", ["text": "Guten Tag."])
  #expect(sound.calls.map(\.tool) == ["sound.extend_audio"] && google.requests.isEmpty)
  #expect(fixture.sounds.last??.isEmpty == false)
  let voice = try fixture.runtime.execute(["avatar.status"])["voice"] as? Message
  #expect(voice?["hasKey"] as? Bool == true && voice?["error"] == nil)
}

@MainActor @Test func soundThatIsNotReadyIsAskedForAgain() async throws {
  let sound = FakeSound()
  sound.pending = 1
  let fixture = try RuntimeFixture(sound: sound)
  defer { fixture.close() }
  try fixture.runtime.start()
  try fixture.runtime.execute(["avatar.voice.set", choice])
  _ = try await fixture.call("avatar.say", ["text": "Guten Tag."])
  let tools = sound.calls.map(\.tool)
  #expect(tools == ["sound.extend_audio", "sound.get_audio_result"])
  #expect(sound.calls.last?.arguments["task_id"] == FakeSound.task)
  #expect(fixture.sounds.last??.isEmpty == false)
}

@MainActor @Test func aRefusalOfSoundIsNamedAndNotRepeated() async throws {
  let sound = FakeSound()
  sound.refusal = "moderation_blocked"
  let fixture = try RuntimeFixture(sound: sound)
  defer { fixture.close() }
  try fixture.runtime.start()
  try fixture.runtime.execute(["avatar.voice.set", choice])
  _ = try await fixture.call("avatar.say", ["text": "Guten Tag."])
  #expect(sound.calls.count == 1 && fixture.sounds == [nil])
  let voice = try fixture.runtime.execute(["avatar.status"])["voice"] as? Message
  #expect(voice?["error"] as? String == "OpenAI Sound: moderation_blocked")
}

@MainActor @Test func anOwnVoiceHasNoKeyToEnter() throws {
  let fixture = try RuntimeFixture(sound: FakeSound())
  defer { fixture.close() }
  try fixture.runtime.start()
  try fixture.runtime.execute(["avatar.voice.set", choice])
  #expect(!fixture.runtime.lacksVoiceKey)
  #expect(fixture.runtime.actions?.askForVoiceKey.isEnabled == false)
  let error = #expect(throws: CommandError.self) {
    try fixture.runtime.execute(["avatar.voice.key"])
  }
  #expect(error?.message.contains("codex login") == true && fixture.actions.isEmpty)
}
