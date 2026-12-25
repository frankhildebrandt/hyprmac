import Foundation
import HyprAvatarControl
import HyprIPC
import Testing

@testable import HyprAvatarApp

private let captain = [
  "description": "An old captain with a creaky voice",
  "sample":
    "Klar zum Ablegen, ihr Landratten, denn heute segeln wir weit hinaus bis hinter den Horizont.",
]

@MainActor @Test func theListNamesTheOwnVoicesAndTheMenuKeepsThem() async throws {
  let sound = FakeSound()
  sound.voices = [("voice_a", "A friendly robot"), ("voice_b", "A calm narrator")]
  let fixture = try RuntimeFixture(sound: sound)
  defer { fixture.close() }
  try fixture.runtime.start()
  let list = try await fixture.call("avatar.voice.list")["result"] as? Message
  let own = try #require(list?["ownVoices"] as? [Message])
  #expect(own.compactMap { $0["voice"] as? String } == ["voice_a", "voice_b"])
  #expect(own.first?["description"] as? String == "A friendly robot")

  fixture.restart()
  try fixture.runtime.start()
  let choices = try #require(fixture.runtime.actions).ownVoices
  #expect(choices.map(\.title) == ["A friendly robot", "A calm narrator"])
  try fixture.runtime.execute(choices[1].args)
  #expect(fixture.runtime.voice?.speaker == "voice_b")
  #expect(fixture.runtime.actions?.ownVoices.map(\.isOn) == [false, true])
}

@MainActor @Test func aMissingCodexDoesNotHideTheOtherVoices() async throws {
  let sound = FakeSound()
  sound.refusal = "Not signed in"
  let fixture = try RuntimeFixture(sound: sound)
  defer { fixture.close() }
  try fixture.runtime.start()
  let list = try await fixture.call("avatar.voice.list")["result"] as? Message
  #expect((list?["voices"] as? [Message])?.count == 30)
  #expect(list?["ownVoicesError"] as? String == "OpenAI Sound: Not signed in")
}

/// Saving takes longer than a client waits.
@MainActor @Test func aNewVoiceIsSavedOnceAndThenSpeaks() async throws {
  let sound = FakeSound()
  let gate = DispatchSemaphore(value: 0)
  sound.gate = gate
  let fixture = try RuntimeFixture(sound: sound)
  defer { fixture.close() }
  try fixture.runtime.start()
  let reply = try await fixture.call("avatar.voice.create", ["voice": captain])
  #expect((reply["result"] as? Message)?["accepted"] as? Bool == true)
  #expect(throws: CommandError.self) {
    try fixture.runtime.execute(["avatar.voice.create", Wire.encode(captain)])
  }
  gate.signal()
  #expect(await eventually { fixture.runtime.voice?.speaker == FakeSound.created })
  #expect(fixture.shown.last?.notices?.last?.kind == .success)
  #expect(fixture.runtime.actions?.ownVoices.first?.isOn == true)
  let call = try #require(sound.calls.first)
  #expect(sound.calls.count == 1 && call.tool == "sound.create_voice")
  #expect(call.arguments["script_hint"] == captain["sample"])
  #expect(call.arguments["description"] == captain["description"])
}

@MainActor @Test func aVoiceThatCouldNotBeSavedIsNamedOnTheStage() async throws {
  let sound = FakeSound()
  sound.refusal = "content_policy_violation"
  let fixture = try RuntimeFixture(sound: sound)
  defer { fixture.close() }
  try fixture.runtime.start()
  let before = fixture.runtime.voice
  try fixture.runtime.execute(["avatar.voice.create", Wire.encode(captain)])
  #expect(await eventually { fixture.shown.last?.notices?.last?.kind == .error })
  #expect(fixture.shown.last?.notices?.last?.text == "OpenAI Sound: content_policy_violation")
  #expect(fixture.runtime.voice == before && sound.calls.count == 1)
}

@Test(arguments: [
  "{}", #"{"description":"A robot"}"#, #"{"description":" ","sample":"Hallo"}"#,
  #"{"description":"A robot","sample":"Hallo","name":"Robo"}"#,
])
func aNewVoiceNeedsADescriptionAndASample(_ voice: String) {
  #expect(throws: CommandError.self) {
    try AvatarCommand.validated(["avatar.voice.create", voice])
  }
}
