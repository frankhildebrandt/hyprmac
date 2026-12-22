import Foundation
import HyprVoice
import Testing

@Test func appleDictationCanBeChosenPerAppWithoutChangingApple() throws {
  let profiles = try config(#"app("editor", {model = "apple-dictation", locale = "de-DE"})"#)
  let editor = profiles.profile(for: "editor")
  #expect(editor.model.rawValue == "apple-dictation")
  #expect(editor.locale == "de-DE")
  #expect(editor.model.sampleRate == 16_000)
  #expect(profiles.profile(for: "other").model == .apple)
}

@Test @MainActor func appleDictationCanTemporarilyOverrideAnotherSpeechModel() throws {
  let setup = VoiceSetup()
  setup.settings = try config(#"app("editor", {model = "openai-live"})"#)
  try setup.offer(["voice.preference", "model", "apple-dictation"])
  #expect(setup.effective.profile(for: "editor").model == .openaiLive)
  setup.acceptChange()
  #expect(setup.effective.profile(for: "editor").model == .appleDictation)
  #expect(setup.overrides.model?.pack == nil)
  setup.resetOverrides()
  #expect(setup.effective.profile(for: "editor").model == .openaiLive)
}

@Test @MainActor func dictationAssetsNeedExplicitConfirmationForTheirOwnLanguage() throws {
  let setup = VoiceSetup()
  setup.settings = try config(#"option("locale", "de-DE")"#)
  try setup.offer(["voice.download", "apple-dictation"])
  guard case .download(let choice, let locale) = setup.proposal else {
    Issue.record("Expected an Apple Dictation download proposal")
    return
  }
  #expect(choice == .appleDictation)
  #expect(locale == "de-DE")
  #expect(setup.proposal?.id.contains("de-DE") == true)
  #expect(!setup.overrides.active)
}

@Test @MainActor func usingPreparedDictationSelectsItAndItsLanguageTogether() throws {
  let setup = VoiceSetup()
  setup.settings = try config(#"option("locale", "en-US")"#)
  setup.useApple("de-DE", engine: .dictation)
  let current = setup.effective.profile(for: "editor")
  #expect(current.model == .appleDictation)
  #expect(current.locale == "de-DE")
  setup.resetOverrides()
  #expect(setup.effective.profile(for: "editor").locale == "en-US")
  #expect(setup.effective.profile(for: "editor").model == .apple)
}

@Test(.timeLimit(.minutes(1))) @MainActor
func appleDictationUsesItsLiveResultForInsertionWithoutAnotherRecognizer() async throws {
  let profile = try config(#"option("model", "apple-dictation")"#).profile(for: "editor")
  let take = SpeechTake(
    profile: profile,
    live: { audio, _, _ in
      for await _ in audio {}
      return "Fertig"
    }, partial: { _ in }, unavailable: { _ in })
  _ = try take.append(Data([0, 60]))
  let text = try await take.finish { _, _ in
    Issue.record("Unexpected second transcription")
    return "Falsch"
  }
  #expect(text == "Fertig")
}

@Test(.timeLimit(.minutes(1))) @MainActor
func appleDictationUsesOnlyTheActiveAppsSpellingsThroughoutTheRecording() async throws {
  let voice = runtime()
  voice.settings = try config(
    """
    app("private.app", {model = "apple-dictation", locale = "de-DE"})
    word("*", "HyprVoice", {"Hyper Voice"})
    word("private.app", "Sabrina Maier", {"Sabrina Meyer"})
    word("other", "Not Here")
    replace("*", "neu", "alt")
    """)
  voice.live = { _, _, _ in
    Issue.record("The original Apple recognizer should stay idle")
    return ""
  }
  voice.cloudKey = { _ in
    Issue.record("Unexpected API key access")
    throw VoiceFailure.key
  }
  voice.dictation = { words in
    #expect(words == ["Sabrina Maier", "HyprVoice"])
    return { audio, locale, publish in
      #expect(locale == "de-DE")
      for await _ in audio { publish("Sabrina") }
      return "Sabrina Meyer nutzt Hyper Voice"
    }
  }
  var inserted = [String]()
  voice.insert = { _, text in
    inserted.append(text)
    return true
  }
  try voice.hold(.start)
  defer { try? _ = voice.execute(.cancel) }
  voice.settings = VoiceSettings()
  try await waitForVoice { voice.state.words == "Sabrina" || voice.state.failure != nil }
  try #require(voice.state.words == "Sabrina")
  try voice.hold(.stop)
  try await waitForVoice { voice.state.dictation.phase == .idle }
  #expect(inserted == ["Sabrina Maier nutzt HyprVoice"])
}

@Test(.timeLimit(.minutes(1))) @MainActor
func appleDictationPrioritizesAppHintsAndKeepsFurtherWordsForLocalCorrection() async throws {
  let voice = runtime()
  let common = (1...101).map { "word('*', 'Name\($0)', {'Alias\($0)'})" }
  voice.settings = try config(
    """
    option("model", "apple-dictation")
    \(common.joined(separator: "\n"))
    word("private.app", "Priority")
    """)
  voice.dictation = { words in
    #expect(words.count == 100)
    #expect(words.first == "Priority")
    #expect(!words.contains("Name101"))
    return { audio, _, _ in
      for await _ in audio {}
      return "Alias101"
    }
  }
  var inserted = ""
  voice.insert = { _, text in
    inserted = text
    return true
  }
  try voice.hold(.start)
  try voice.hold(.stop)
  try await waitForVoice { voice.state.dictation.phase == .idle }
  #expect(inserted == "Name101")
}
