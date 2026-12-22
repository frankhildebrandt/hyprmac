import Foundation
import HyprConfig
import HyprIPC
import HyprVoice
import Synchronization
import Testing

@Test func groqSelectionIsExplicitAndCanDifferByApp() throws {
  let prefs = try config(
    """
    app("chat", {model="groq-whisper-large-v3",locale="de-DE"})
    app("mail", {model="groq-whisper-large-v3-turbo",locale="es-ES"})
    """)
  #expect(prefs.profile(for: "chat").model.rawValue == "groq-whisper-large-v3")
  #expect(prefs.profile(for: "mail").model.rawValue == "groq-whisper-large-v3-turbo")
  #expect(prefs.profile(for: "other").model == .apple)
  #expect(throws: CommandError.self) { try config("option('groq_api_key','private')") }
}

@Test(arguments: ["whisper-large-v3", "whisper-large-v3-turbo"])
func groqReceivesOnlyTheSelectedWhisperModelLanguageAndWave(model: String) async throws {
  let prefs = try config(
    """
    replace("*", "private", "ConfidentialTerm")
    app("chat.private", {model="groq-\(model)", locale="de-AT"})
    """)
  let profile = prefs.profile(for: "chat.private")
  let wave = Recording().wave
  let text = try await CloudSpeech.transcribe(wave, for: profile, key: "groq-test") { request in
    #expect(request.url?.absoluteString == "https://api.groq.com/openai/v1/audio/transcriptions")
    #expect(request.httpMethod == "POST")
    #expect(request.value(forHTTPHeaderField: "Authorization") == "Bearer groq-test")
    let body = try #require(request.httpBody)
    let content = String(decoding: body, as: UTF8.self)
    #expect(content.contains("name=\"model\"\r\n\r\n\(model)\r\n"))
    #expect(content.contains("name=\"language\"\r\n\r\nde\r\n"))
    #expect(content.contains("name=\"file\"; filename=\"audio.wav\""))
    #expect(body.range(of: wave) != nil)
    for forbidden in ["languages[]", "groq-test", "chat.private", "ConfidentialTerm"] {
      #expect(!content.contains(forbidden))
    }
    return (Data(#"{"text":"Schönen Abend!","x_groq":{"id":"test"}}"#.utf8), 200)
  }
  #expect(text == "Schönen Abend!")
}

@Test(.timeLimit(.minutes(1)), arguments: ["groq-whisper-large-v3", "groq-whisper-large-v3-turbo"])
@MainActor func groqUsesItsOwnKeyAndSendsOnlyOnRelease(model: String) async throws {
  let voice = runtime()
  voice.settings = try config("option('model','\(model)')")
  var keys: [VoiceKey] = []
  voice.cloudKey = {
    keys.append($0)
    return "groq-test"
  }
  let uploads = Mutex(0)
  voice.cloudSend = { request in
    #expect(request.url?.host == "api.groq.com")
    #expect(request.value(forHTTPHeaderField: "Authorization") == "Bearer groq-test")
    uploads.withLock { $0 += 1 }
    return (Data(#"{"text":"Hallo aus dem Test"}"#.utf8), 200)
  }
  var inserted = [String]()
  voice.insert = { _, words in
    inserted.append(words)
    return true
  }
  try voice.hold(.start)
  try await waitForVoice { !voice.state.words.isEmpty }
  #expect(keys == [.groq])
  #expect(voice.state.words == "Noch offen")
  #expect(uploads.withLock { $0 } == 0)
  try voice.hold(.stop)
  try await waitForVoice { voice.state.dictation.phase == .idle }
  #expect(uploads.withLock { $0 } == 1)
  #expect(inserted == ["Hallo aus dem Test"])
}

@Test(arguments: ["groq-whisper-large-v3", "groq-whisper-large-v3-turbo"])
@MainActor func bothGroqModelsCanOverrideLuaOnlyAfterConfirmation(model: String) throws {
  let setup = VoiceSetup()
  setup.settings = try config("app('notes', {model='openai'})")
  try setup.offer(["voice.preference", "model", model])
  #expect(setup.effective.profile(for: "notes").model == .openai)
  setup.acceptChange()
  let choice = try #require(setup.overrides.model)
  #expect(choice.rawValue == model)
  #expect(setup.effective.profile(for: "notes").model.rawValue == model)
  #expect(choice.pack == nil)
  #expect(throws: CommandError.self) { try setup.offer(["voice.download", model]) }
  setup.resetOverrides()
  #expect(setup.effective.profile(for: "notes").model == .openai)
}

@Test @MainActor func groqConfirmationNamesTheRecipientAndNeverReadsAKeyBeforeConsent() throws {
  let text = AppText(.en)
  for model in [VoiceModel.groqWhisper, .groqTurbo] {
    let voice = runtime()
    voice.settings = try config("option('model','\(model.rawValue)')")
    voice.cloudKey = { _ in
      Issue.record("No key should be read until consent")
      throw VoiceFailure.key
    }
    try voice.execute(.start, remote: true)
    #expect(voice.state.caption(text).contains("Groq"))
    #expect(voice.state.caption(text).contains("release"))
    #expect(model.apiNotice(text)?.contains("Groq") == true)
    #expect(model.apiNotice(text)?.contains("release") == true)
    #expect(voice.state.dictation.phase == .idle)
    try voice.execute(.cancel)
  }
}

@Test @MainActor func aMissingGroqKeyStopsBeforeTheMicrophoneAndNamesTheRightProvider() throws {
  let voice = runtime()
  voice.settings = try config("option('model','groq-whisper-large-v3-turbo')")
  voice.cloudKey = { provider in
    #expect(provider == .groq)
    throw VoiceFailure.key
  }
  voice.capture = { _ in
    Issue.record("Do not start a recording without a key")
    throw VoiceFailure.microphone
  }
  do {
    try voice.hold(.start)
    Issue.record("Expected a missing key error")
  } catch let failure as VoiceFailure {
    voice.state.failure = failure
  }
  #expect(voice.state.action == .settings)
  #expect(voice.state.caption(AppText(.en)).contains("Groq"))
  #expect(voice.state.dictation.phase == .idle)
}

@Test(.timeLimit(.minutes(1)), arguments: [200, 401, 403, 429, 503]) @MainActor
func groqFailuresOfferNoAutomaticRetryOrOtherProvider(status: Int) async throws {
  let voice = runtime()
  voice.settings = try config("option('model','groq-whisper-large-v3')")
  voice.cloudKey = { provider in
    #expect(provider == .groq)
    return "test"
  }
  let requests = Mutex(0)
  voice.cloudSend = { request in
    #expect(request.url?.host == "api.groq.com")
    requests.withLock { $0 += 1 }
    return (Data(#"{"error":{"message":"private response"}}"#.utf8), status)
  }
  try voice.hold(.start)
  try voice.hold(.stop)
  try await waitForVoice { voice.state.dictation.phase == .idle }
  let message = voice.state.caption(AppText(.en))
  #expect(message.contains("Groq"))
  #expect(!message.contains("private response"))
  #expect(message.contains("limit") == (status == 429))
  #expect((voice.state.action == .settings) == [401, 403].contains(status))
  #expect(voice.state.pending == nil)
  #expect(requests.withLock { $0 } == 1)
}

@Test func groqUsesAutoDetectionWhenTheLocaleHasNoTwoLetterLanguage() async throws {
  let profile = try config("option('model','groq-whisper-large-v3') option('locale','fil-PH')")
    .profile(for: "example")
  _ = try await CloudSpeech.transcribe(Data(), for: profile, key: "groq-test") { request in
    let content = String(decoding: try #require(request.httpBody), as: UTF8.self)
    #expect(!content.contains("name=\"language\""))
    return (Data(#"{"text":"Kumusta"}"#.utf8), 200)
  }
}
