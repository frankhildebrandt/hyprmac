import Foundation
import HyprIPC
import HyprVoice
import Testing

@Test @MainActor func temporarySettingsSurviveReloadAndResetToTheLatestLuaForEveryApp() throws {
  let setup = VoiceSetup()
  setup.settings = try config(
    """
    option("locale", "de-DE")
    app("chat", {model="openai",locale="en-US",newline="umbruch"})
    replace("*", "hyper", "Hypr")
    bind("rightalt", "voice.hold")
    """)
  #expect(setup.effective.profile(for: "chat").model == .openai)
  setup.overrides.model = .whisperSmall
  setup.overrides.locale = "it-IT"
  setup.overrides.punctuation = .sentence
  let effective = setup.effective
  #expect(effective.rightOption)
  #expect(effective.speechLocales == ["it-IT"])
  #expect(effective.profile(for: "chat").model == .whisper)
  #expect(effective.profile(for: "mail").locale == "it-IT")
  #expect(effective.profile(for: "chat").format("hyper umbruch test") == "Hypr\ntest.")
  setup.settings = try config("option('locale','fr-FR') app('chat',{model='parakeet'})")
  #expect(setup.effective.profile(for: "chat").model == .whisper)
  #expect(setup.effective.profile(for: "chat").locale == "it-IT")
  #expect(!setup.effective.rightOption)
  let restarted = VoiceSetup()
  restarted.settings = setup.settings
  #expect(restarted.effective.profile(for: "chat").model == .parakeet)
  setup.resetOverrides()
  #expect(setup.effective.profile(for: "chat") == restarted.effective.profile(for: "chat"))
  #expect(setup.effective.speechLocales == ["fr-FR"])
  #expect(!setup.overrides.active)
}

@Test @MainActor func theSocketCanProposeButCannotApplyOrReplaceAVoiceSetting() async throws {
  let voice = runtime()
  let socket = try VoiceSocket(voice)
  defer { socket.close() }
  let setup = VoiceSetup()
  voice.propose = { try setup.offer($0) }
  voice.hasProposal = { setup.proposal != nil }
  func request(_ method: String, _ params: [String: String]) async throws -> Message {
    try Wire.decode(await socket.request(method, params))
  }
  let pending = try await request("voice.preference", ["setting": "model", "value": "openai"])
  #expect((pending["result"] as? Message)?["confirmationRequired"] as? Bool == true)
  #expect(try voice.execute(.status)["confirmationRequired"] as? Bool == true)
  #expect(setup.effective.profile(for: "").model == .apple)
  let second = try await request("voice.download", ["model": "parakeet"])
  #expect(second["error"] != nil)
  #expect(setup.downloading == nil)
  setup.acceptChange()
  #expect(try voice.execute(.status)["confirmationRequired"] as? Bool == false)
  #expect(setup.effective.profile(for: "").model == .openai)
  _ = try await request("voice.reset", [:])
  #expect(setup.effective.profile(for: "").model == .openai)
  setup.acceptChange()
  #expect(!setup.overrides.active)
  for (key, value) in [
    ("apiKey", "a"), ("model", "../path"), ("locale", "falscher wert"), ("punctuation", "bad"),
  ] {
    let bad = try await request("voice.preference", ["setting": key, "value": value])
    #expect(bad["error"] != nil)
    #expect(setup.proposal == nil)
  }
  let prepare = try await request("voice.download", ["model": "parakeet"])
  #expect(prepare["result"] != nil)
  #expect(setup.proposal != nil)
  #expect(setup.downloading == nil)
}

@Test @MainActor func theLuaWhisperVariantReturnsAfterAOneSessionSelection() throws {
  let setup = VoiceSetup()
  setup.settings = try config("option('model','whisper')")
  #expect(setup.effective.local.whisperSize == .whisperBase)
  setup.settings = try config("option('model','whisper') option('whisper_size','tiny')")
  #expect(setup.effective.local.whisperSize == .whisperTiny)
  setup.overrides.model = .whisperSmall
  #expect(setup.effective.local.whisperSize == .whisperSmall)
  setup.resetOverrides()
  #expect(setup.effective.local.whisperSize == .whisperTiny)
  #expect(throws: CommandError.self) { try config("option('whisper_size','large')") }
}

@Test(arguments: [
  ("apple-dictation", VoiceModel.appleDictation), ("openai-live", .openaiLive),
  ("groq-whisper-large-v3", .groqWhisper), ("groq-whisper-large-v3-turbo", .groqTurbo),
])
@MainActor func aSpeechModelReplacesTheLuaRuleOnlyAfterConfirmation(
  name: String, model: VoiceModel
) throws {
  let setup = VoiceSetup()
  setup.settings = try config("app('notes', {model='openai'})")
  try setup.offer(["voice.preference", "model", name])
  #expect(setup.effective.profile(for: "notes").model == .openai)
  setup.acceptChange()
  #expect(setup.effective.profile(for: "notes").model == model)
  #expect(setup.overrides.model?.rawValue == name)
  setup.resetOverrides()
  #expect(setup.effective.profile(for: "notes").model == .openai)
}

@Test(arguments: [VoiceChoice.openaiLive, .groqWhisper, .groqTurbo])
@MainActor func cloudModelsHaveNothingToDownload(_ choice: VoiceChoice) {
  #expect(choice.pack == nil)
  #expect(throws: CommandError.self) {
    try VoiceSetup().offer(["voice.download", choice.rawValue])
  }
}

@Test func macOSItselfProvidesTheDictationModel() {
  #expect(VoiceChoice.appleDictation.pack == nil)
}
