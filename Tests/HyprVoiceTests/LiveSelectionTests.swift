import HyprConfig
import HyprIPC
import HyprVoice
import Testing

@Test func streamingRequiresAnExplicitModelAndRespectsPerAppRules() throws {
  let prefs = try config(
    """
    app("editor", {model="openai-live", locale="de-DE"})
    app("mail", {model="openai"})
    """)
  #expect(prefs.profile(for: "editor").model.rawValue == "openai-live")
  #expect(prefs.profile(for: "mail").model == .openai)
  #expect(prefs.profile(for: "other").model == .apple)
}

@Test @MainActor func usingTheLiveAPITemporarilyRequiresLocalConfirmationAndNeverADownload() throws
{
  let setup = VoiceSetup()
  setup.settings = try config("option('model','openai')")
  try setup.offer(["voice.preference", "model", "openai-live"])
  #expect(setup.effective.profile(for: "editor").model == .openai)
  setup.acceptChange()
  #expect(setup.effective.profile(for: "editor").model == .openaiLive)
  #expect(setup.overrides.model?.rawValue == "openai-live")
  #expect(setup.overrides.model?.pack == nil)
  #expect(throws: CommandError.self) { try setup.offer(["voice.download", "openai-live"]) }
  setup.resetOverrides()
  #expect(setup.effective.profile(for: "editor").model == .openai)
}

@Test @MainActor func theAudioDisclosureDistinguishesStreamingFromUploadingTheFinishedClip() throws
{
  let text = AppText(.en)
  #expect(VoiceModel.apple.apiNotice(text) == nil)
  #expect(VoiceModel.openaiLive.apiNotice(text)?.contains("as you speak") == true)
  #expect(VoiceModel.openai.apiNotice(text)?.contains("as you speak") == false)
}

@Test @MainActor func theLiveModelRequiresTheAPIKeyBeforeStartingTheMicrophone() throws {
  let voice = runtime()
  voice.settings = try config("option('model','openai-live')")
  voice.cloudKey = { _ in throw VoiceFailure.key }
  voice.capture = { _ in
    Issue.record("The microphone must stay off")
    throw VoiceFailure.microphone
  }
  #expect(throws: VoiceFailure.key) { try voice.execute(.start) }
  #expect(voice.state.dictation.phase == .idle)
}

@Test @MainActor func aClientCannotStartStreamingUntilTheUserConfirmsThePaidTransfer() throws {
  let peer = livePeer()
  let voice = try liveRuntime(peer)
  var keyRead = false
  voice.cloudKey = { _ in
    keyRead = true
    return "mock-live-secret"
  }
  try voice.execute(.start, remote: true)
  let caption = voice.state.caption(AppText(.en))
  #expect(caption.contains("OpenAI"))
  #expect(caption.contains("API charges"))
  #expect(!keyRead)
  #expect(peer.connections.isEmpty)
  #expect(voice.state.dictation.phase == .idle)
  try voice.execute(.cancel)
}
