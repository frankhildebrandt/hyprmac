import Foundation
import HyprConfig
import HyprIPC
import HyprVoice
import Testing

@Test func textCorrectionRequiresExplicitOptInAndCanBeDisabledPerApp() throws {
  let configured = try config(
    """
    app("mail",{rewrite="chatgpt"})
    """)
  #expect(!configured.profile(for: "editor").rewrite)
  #expect(configured.profile(for: "mail").rewrite)
  #expect(
    try !config("option('rewrite','chatgpt') app('editor',{rewrite='off'})")
      .profile(for: "editor").rewrite)
  #expect(throws: CommandError.self) { try config("option('rewrite','anything')") }
}

@Test(.timeLimit(.minutes(1))) @MainActor
func correctionRunsOnceBeforePrivateReplacementsForOptedInAppsOnly() async throws {
  let voice = runtime()
  voice.settings = try config(
    """
    replace("*", "Nachricht", "Privat")
    app("private.app",{rewrite="chatgpt", punctuation="sentence"})
    """)
  var sent = [String]()
  var inserted = [String]()
  voice.insert = { _, words in
    inserted.append(words)
    return true
  }
  voice.proofreader = {
    { text, valid in
      #expect(await valid())
      sent.append(text)
      return "Eine Nachricht"
    }
  }
  try voice.execute(.start)
  #expect(sent.isEmpty)
  try voice.execute(.stop)
  try await waitForVoice { voice.state.dictation.phase == .idle }
  #expect(sent == ["Geheime Nachricht"])
  #expect(inserted == ["Eine Privat."])
  voice.settings = VoiceSettings()
  try voice.execute(.start)
  try voice.execute(.stop)
  try await waitForVoice { voice.state.dictation.phase == .idle }
  #expect(sent.count == 1)
  #expect(inserted.last == "Geheime Nachricht")
}

@Test(.timeLimit(.minutes(1)), arguments: ["", " \t ", "bad\ntext", "bad\u{1b}", "error"])
@MainActor func aFailedOrUnsafeCorrectionKeepsTheOriginalDictation(answer: String) async throws {
  let voice = runtime()
  voice.settings = try config("option('rewrite','chatgpt')")
  var inserted = [String]()
  voice.insert = { _, words in
    inserted.append(words)
    return true
  }
  voice.proofreader = {
    { _, _ in
      if answer == "error" { throw URLError(.notConnectedToInternet) }
      return answer
    }
  }
  try voice.execute(.start)
  try voice.execute(.stop)
  try await waitForVoice { voice.state.dictation.phase == .idle }
  #expect(inserted == ["Geheime Nachricht"])
}

@Test(.timeLimit(.minutes(1))) @MainActor
func theTargetMustStillMatchBeforeSendingAnyDictationText() async throws {
  let voice = runtime()
  voice.settings = try config("option('rewrite','chatgpt')")
  voice.proofreader = {
    { _, _ in
      Issue.record("Unexpected text upload")
      return ""
    }
  }
  try voice.execute(.start)
  voice.target = { focus(pid: 128002) }
  try voice.execute(.stop)
  try await waitForVoice { voice.state.dictation.phase == .idle }
  #expect(voice.state.pending == "Geheime Nachricht")
}

@Test @MainActor func theTemporaryCorrectionChoiceResetsToIndependentLuaRules() throws {
  let setup = VoiceSetup()
  setup.settings = try config("app('mail',{rewrite='chatgpt'})")
  #expect(setup.effective.profile(for: "mail").rewrite)
  #expect(!setup.effective.profile(for: "code").rewrite)
  try setup.offer(["voice.preference", "rewrite", "chatgpt"])
  #expect(!setup.effective.profile(for: "code").rewrite)
  setup.acceptChange()
  #expect(setup.overrides.active && setup.effective.profile(for: "code").rewrite)
  setup.overrides.rewrite = false
  #expect(!setup.effective.profile(for: "mail").rewrite)
  setup.resetOverrides()
  #expect(!setup.overrides.active)
  #expect(setup.effective.profile(for: "mail").rewrite)
  #expect(!setup.effective.profile(for: "code").rewrite)
  #expect(throws: CommandError.self) { try setup.offer(["voice.preference", "rewrite", "custom"]) }
}

@Test @MainActor func menuBarAnnouncesCorrectionOnlyForAnActiveOptedInAccount() throws {
  let voice = runtime()
  let text = AppText(.en)
  voice.settings = try config("option('rewrite','chatgpt')")
  try voice.execute(.start)
  #expect(!voice.state.usingChatGPT)
  try voice.execute(.cancel)
  voice.proofreader = { { words, _ in words } }
  try voice.execute(.start)
  #expect(voice.state.usingChatGPT)
  let detail = voice.state.menuDescription(text)
  #expect(detail.contains("Apple + ChatGPT"))
  #expect(detail.contains("Private Mail"))
  try voice.execute(.stop)
  #expect(voice.state.usingChatGPT)
  try voice.execute(.cancel)
  #expect(!voice.state.usingChatGPT)
  #expect(voice.state.menuDescription(text) == "HyprVoice")
  voice.settings = VoiceSettings()
  try voice.execute(.start)
  #expect(!voice.state.usingChatGPT)
  try voice.execute(.cancel)
}

@Test(.timeLimit(.minutes(1))) @MainActor
func aSlowCorrectionCannotDiscardACompletedTranscriptAtTheSpeechDeadline() async throws {
  let voice = runtime()
  voice.transcriptionLimit = .milliseconds(300)
  voice.settings = try config("option('rewrite','chatgpt')")
  voice.proofreader = {
    { _, _ in
      try await Task.sleep(for: .milliseconds(450))
      throw URLError(.timedOut)
    }
  }
  var inserted = [String]()
  voice.insert = { _, words in
    inserted.append(words)
    return true
  }
  try voice.execute(.start)
  try voice.execute(.stop)
  try await waitForVoice { voice.state.dictation.phase == .idle }
  #expect(inserted == ["Geheime Nachricht"])
  #expect(voice.state.failure == nil)
}
