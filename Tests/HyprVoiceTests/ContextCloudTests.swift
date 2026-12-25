import Foundation
import HyprVoice
import Testing

@Test func openAIReceivesAFieldPromptOnlyForAnExplicitAppAlongsideApprovedKeywords()
  async throws
{
  let settings = try config(
    """
    option("model", "openai")
    word("*", "HyprVoice", {}, {cloud = true})
    word("*", "NoHint")
    app("editor", {context = "cloud"})
    app("notes", {context = "off"})
    """)
  for bundle in ["editor", "notes", "mail"] {
    let profile = settings.profile(for: bundle)
    _ = try await CloudSpeech.transcribe(
      Data(), for: profile, key: "test", context: "Text vor\n  dem Cursor."
    ) { request in
      let body = String(decoding: try #require(request.httpBody), as: UTF8.self)
      #expect(body.contains("name=\"keywords[]\"\r\n\r\nHyprVoice\r\n"))
      #expect(!body.contains("NoHint"))
      if bundle == "editor" {
        #expect(body.contains("name=\"prompt\"\r\n\r\nText vor dem Cursor.\r\n"))
      } else {
        #expect(!body.contains("Cursor"))
        #expect(!body.contains("prompt"))
      }
      return (Data(#"{"text":"OK"}"#.utf8), 200)
    }
  }
}

@Test(arguments: [VoiceModel.groqWhisper, .groqTurbo])
func groqFitsContextAfterManualHintsAndKeepsTheEndOfTheSentence(_ model: VoiceModel)
  async throws
{
  let settings = try config(
    """
    option("model", "\(model.rawValue)")
    word("*", "HyprVoice", {}, {cloud = true})
    app("editor", {context = "cloud"})
    """)
  let prefix = "Start " + String(repeating: "ä🪴 ", count: 70) + "letzter Satz"
  for bundle in ["editor", "other"] {
    _ = try await CloudSpeech.transcribe(
      Data(), for: settings.profile(for: bundle), key: "test", context: prefix
    ) { request in
      let body = String(decoding: try #require(request.httpBody), as: UTF8.self)
      let fields = body.components(separatedBy: "name=\"prompt\"\r\n\r\n")
      try #require(fields.count == 2)
      let prompt = try #require(fields[1].components(separatedBy: "\r\n--").first)
      #expect(prompt.utf8.count <= 224)
      #expect(!prompt.contains("�"))
      #expect(!prompt.contains("Start"))
      if bundle == "editor" {
        #expect(prompt.hasPrefix("HyprVoice"))
        #expect(prompt.hasSuffix("letzter Satz"))
        #expect(prompt.contains("ä🪴"))
      } else {
        #expect(prompt == "HyprVoice")
      }
      return (Data(#"{"text":"OK"}"#.utf8), 200)
    }
  }
}

@Test(
  .timeLimit(.minutes(1)), arguments: [VoiceModel.openai, .groqWhisper, .groqTurbo]
) @MainActor
func fileTranscriptionReadsAfterReleaseOnlyWithAppPermission(_ model: VoiceModel)
  async throws
{
  for mode in ["cloud", "local", "off"] {
    let voice = runtime()
    voice.settings = try config(
      """
      app("private.app", {model = "\(model.rawValue)", context = "\(mode)", rewrite = "chatgpt"})
      """)
    voice.cloudKey = { _ in "fake-key" }
    let field = contextField(voice, "vorheriger Text")
    voice.cloudSend = { request in
      let body = String(decoding: try #require(request.httpBody), as: UTF8.self)
      #expect(body.contains("vorheriger Text") == (mode == "cloud"))
      return (Data(#"{"text":"neu"}"#.utf8), 200)
    }
    var revised = ""
    var delivered = ""
    voice.rewriter = { _, _ in
      { raw, _ in
        revised = raw
        return "Neu."
      }
    }
    voice.insert = { _, words in
      delivered = words
      return true
    }
    try voice.hold(.start)
    #expect(field.queries.count == 0)
    try voice.hold(.stop)
    try await waitForVoice { voice.state.dictation.phase == .idle }
    #expect(field.queries.count == (mode == "cloud" ? 1 : 0))
    #expect(revised == "neu")
    #expect(delivered == "Neu.")
  }
}

@Test(.timeLimit(.minutes(1))) @MainActor
func revokingTheAppGrantBeforeReleaseOmitsTheContextAndSkipsTheRead() async throws {
  let voice = runtime()
  voice.settings = try config(#"app("private.app", {model = "openai", context = "cloud"})"#)
  voice.cloudKey = { _ in "test" }
  let field = contextField(voice, "Private text")
  field.onRead = { Issue.record("A revoked grant must not read the field") }
  voice.cloudSend = { request in
    let body = String(decoding: try #require(request.httpBody), as: UTF8.self)
    #expect(!body.contains("Private text"))
    #expect(!body.contains("prompt"))
    return (Data(#"{"text":"OK"}"#.utf8), 200)
  }
  voice.insert = { _, _ in true }
  try voice.hold(.start)
  voice.settings = try config(#"app("private.app", {model = "openai", context = "off"})"#)
  try voice.hold(.stop)
  try await waitForVoice { voice.state.dictation.phase == .idle }
  #expect(voice.state.failure == nil)
}
