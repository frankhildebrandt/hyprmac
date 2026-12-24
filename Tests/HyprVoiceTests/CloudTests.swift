import Foundation
import HyprVoice
import Testing

@Test func cloudReceivesOnlyAudioAndTheExplicitLanguageForTheSelectedApp() async throws {
  let prefs = try config(
    """
    replace("*", "private", "ConfidentialTerm")
    app("mail.private", {model="openai",locale="de-AT"})
    """)
  let app = prefs.profile(for: "mail.private")
  let wav = Recording().wave
  let text = try await CloudSpeech.transcribe(wav, for: app, key: "unit-test-token") { request in
    #expect(request.url?.absoluteString == "https://api.openai.com/v1/audio/transcriptions")
    #expect(request.httpMethod == "POST")
    #expect(request.value(forHTTPHeaderField: "Authorization") == "Bearer unit-test-token")
    let body = try #require(request.httpBody)
    let content = String(decoding: body, as: UTF8.self)
    #expect(content.contains("name=\"model\"\r\n\r\ngpt-transcribe\r\n"))
    #expect(content.contains("name=\"languages[]\"\r\n\r\nde\r\n"))
    #expect(content.contains("name=\"file\"; filename=\"audio.wav\""))
    #expect(body.range(of: wav) != nil)
    #expect(!content.contains("unit-test-token"))
    #expect(!content.contains("mail.private"))
    #expect(!content.contains("ConfidentialTerm"))
    return (Data(#"{"text":"Schönen Abend!","languages":[{"code":"de"}]}"#.utf8), 200)
  }
  #expect(text == "Schönen Abend!")
  await #expect(throws: VoiceFailure.service) {
    try await CloudSpeech.transcribe(wav, for: prefs.profile(for: "other"), key: "fake") { _ in
      Issue.record("Audio from a local profile left the client")
      return (Data(), 200)
    }
  }
}

@Test func missingKeysAndFailedTranscriptionsNeverSendOrInsertErrorText() async throws {
  let profile = try config("option('model','openai')").profile(for: "any")
  for key in ["", " ", "test key"] {
    await #expect(throws: VoiceFailure.key) {
      try await CloudSpeech.transcribe(Data(), for: profile, key: key) { _ in
        Issue.record("Invalid credentials reached the transport")
        return (Data(), 403)
      }
    }
  }
  for status in [401, 403, 429, 500] {
    await #expect(throws: status == 401 || status == 403 ? VoiceFailure.key : .service) {
      try await CloudSpeech.transcribe(Data(), for: profile, key: "fake") { _ in
        (Data(#"{"text":"error"}"#.utf8), status)
      }
    }
  }
}
