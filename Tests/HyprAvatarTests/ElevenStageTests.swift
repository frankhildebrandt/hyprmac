import Foundation
import HyprAvatarControl
import HyprIPC
import Testing

@testable import HyprAvatarApp

private let captain = "21m00Tcm4TlvDq8ikWAM"
private let robot = "JBFqnCBsd6RMkjVDRZzb"
private let voice = #"voice({ voice = "\#(captain)", language = "de-DE" })"#
private let key = #"option("elevenlabs_key", "sk_eleven")"#

private var account: [Message] {
  [
    [
      "voice_id": captain, "name": "Captain", "description": "Old and creaky",
      "labels": ["gender": "male", "language": "de"],
    ],
    ["voice_id": robot, "name": "Robot", "description": NSNull(), "labels": [String: String]()],
  ]
}

@MainActor private func stage(_ config: String, _ eleven: FakeEleven) throws -> RuntimeFixture {
  let fixture = try RuntimeFixture(config: config, eleven: eleven)
  try fixture.runtime.start()
  return fixture
}

@MainActor @Test func theFigureSpeaksWithElevenLabsAndTheKeyOfTheConfiguration() async throws {
  let eleven = FakeEleven()
  let fixture = try stage(voice + "\n" + key, eleven)
  defer { fixture.close() }
  _ = try await fixture.call("avatar.say", ["text": "Guten Tag."])
  #expect(eleven.keys == ["sk_eleven"] && fixture.sounds.last??.isEmpty == false)
  let status = try fixture.runtime.execute(["avatar.status"])
  let shown = status["voice"] as? Message
  #expect(shown?["hasKey"] as? Bool == true && shown?["error"] == nil)
  #expect(try !Wire.encode(status).contains("sk_eleven"))
}

/// The smallest plan of ElevenLabs refuses more.
@MainActor @Test func elevenLabsSpeaksOnlyTwoSentencesAtOnce() async throws {
  let eleven = FakeEleven()
  let fixture = try stage(voice + "\n" + key, eleven)
  defer { fixture.close() }
  let slides = (1...8).map { ["card": ["title": "a"], "say": "Satz \($0)."] as Message }
  _ = try await fixture.call("avatar.deck.open", ["deck": ["slides": slides]])
  #expect(await eventually { eleven.requests.count == 8 })
  #expect(eleven.crowd == 2)
}

@MainActor @Test func theListNamesAllVoicesOfTheAccountAndTheMenuKeepsThem() async throws {
  let eleven = FakeEleven()
  try eleven.offer([account[0]], [account[1]])
  let fixture = try stage(key, eleven)
  defer { fixture.close() }
  let list = try await fixture.call("avatar.voice.list")["result"] as? Message
  let voices = try #require(list?["elevenLabsVoices"] as? [Message])
  #expect(voices.compactMap { $0["voice"] as? String } == [captain, robot])
  #expect(voices.compactMap { $0["name"] as? String } == ["Captain", "Robot"])
  #expect(voices.first?["description"] as? String == "Old and creaky, male, de")
  #expect(eleven.keys == ["sk_eleven", "sk_eleven"] && list?["elevenLabsVoicesError"] == nil)

  fixture.restart()
  try fixture.runtime.start()
  try fixture.runtime.execute([
    "avatar.voice.set", #"{"model":"eleven_flash_v2_5","voice":"\#(captain)"}"#,
  ])
  let choices = try #require(fixture.runtime.actions).elevenVoices
  #expect(choices.map(\.title) == ["Captain", "Robot"] && choices.map(\.isOn) == [true, false])
  try fixture.runtime.execute(choices[1].args)
  #expect(fixture.runtime.voice?.model == .elevenFlash && fixture.runtime.voice?.speaker == robot)
}

@MainActor @Test func theMenuChangesTheModelOfAVoiceFromElevenLabs() throws {
  let fixture = try stage(voice, FakeEleven())
  defer { fixture.close() }
  let models = try #require(fixture.runtime.actions).voiceModels
  #expect(models.filter(\.isOn).map(\.title) == ["Eleven v4"])
  let flash = try #require(models.first { $0.title == "Eleven Flash v2.5" })
  try fixture.runtime.execute(flash.args)
  #expect(fixture.runtime.voice?.model == .elevenFlash)
  #expect(fixture.runtime.voice?.speaker == captain)
}

/// Whoever has no key yet cannot see a voice, so the question for it does not depend on the chosen one.
@MainActor @Test func aNewKeyBringsTheVoicesOfElevenLabs() async throws {
  let eleven = FakeEleven()
  try eleven.offer(account)
  let fixture = try stage("", eleven)
  defer { fixture.close() }
  let list = try await fixture.call("avatar.voice.list")["result"] as? Message
  let error = list?["elevenLabsVoicesError"] as? String
  #expect(error?.contains("avatar.voice.connect") == true && eleven.requests.isEmpty)
  #expect(!fixture.runtime.neededServices.contains(.elevenLabs))

  try fixture.runtime.execute(["avatar.voice.connect", "elevenlabs"])
  #expect(fixture.actions == [.askForVoiceKey] && fixture.runtime.askedService == .elevenLabs)
  fixture.runtime.enterVoiceKey("sk_new", for: .elevenLabs)
  #expect(await eventually { fixture.runtime.actions?.elevenVoices.count == 2 })
  #expect(eleven.keys == ["sk_new"])
  #expect(fixture.runtime.neededServices.contains(.elevenLabs))

  try fixture.runtime.execute(["avatar.voice.key"])
  #expect(fixture.runtime.askedService == .cloud)
}

/// Such a key belongs to the account, but the user has restricted it too much.
@MainActor @Test func aKeyThatMayNotReadTheVoicesIsNamedOnTheStage() async throws {
  let eleven = FakeEleven()
  try eleven.refuse("Missing the permission voices_read")
  let fixture = try stage("", eleven)
  defer { fixture.close() }
  fixture.runtime.enterVoiceKey("sk_new", for: .elevenLabs)
  #expect(await eventually { fixture.shown.last?.notices?.last?.kind == .error })
  let notice = fixture.shown.last?.notices?.last
  #expect(notice?.text == "ElevenLabs: Missing the permission voices_read")
}

@MainActor @Test func reloadingTheVoicesInTheMenuNamesTheReasonOfAFailure() async throws {
  let eleven = FakeEleven()
  try eleven.refuse("Missing the permission voices_read")
  let fixture = try stage(key, eleven)
  defer { fixture.close() }
  fixture.runtime.run(["avatar.voice.list"])
  #expect(await eventually { fixture.shown.last?.notices?.last?.kind == .error })
}

/// Whoever only uses the voices of ChatGPT does not want to read about ElevenLabs.
@MainActor @Test func reloadingTheVoicesIsQuietWithoutElevenLabs() async throws {
  let fixture = try stage("", FakeEleven())
  defer { fixture.close() }
  fixture.runtime.run(["avatar.voice.list"])
  let list = try await fixture.call("avatar.voice.list")["result"] as? Message
  #expect(list?["elevenLabsVoicesError"] != nil && fixture.shown.last?.notices == nil)
}

/// Otherwise the app would claim after a restart that there is no key.
@MainActor @Test func theAppStillNeedsAKeyWhoseVoicesItCouldNotRead() async throws {
  let eleven = FakeEleven()
  try eleven.refuse("Missing the permission voices_read")
  let fixture = try stage("", eleven)
  defer { fixture.close() }
  fixture.runtime.enterVoiceKey("sk_new", for: .elevenLabs)
  fixture.restart()
  try fixture.runtime.start()
  #expect(fixture.runtime.neededServices.contains(.elevenLabs))
}
