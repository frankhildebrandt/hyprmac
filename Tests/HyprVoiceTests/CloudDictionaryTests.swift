import Foundation
import HyprVoice
import Testing

private let dictionary = """
  word("*", "HyprVoice", {"Hyper Lives"}, {cloud=true})
  word("*", "PrivateName", {"Private Alias"})
  word("private.app", "Öffentlich", {"Other Alias"}, {cloud=true})
  word("another.app", "AnotherName", {}, {cloud=true})
  replace("*", "Private Replace", "LegacyName")
  """

@Test func transcribeReceivesRepeatedSafeKeywordsForThisAppOnly() async throws {
  let profile = try config(
    """
    option("model", "openai")
    \(dictionary)
    word("*", "Less<", {}, {cloud=true})
    word("*", "More>", {}, {cloud=true})
    """
  ).profile(for: "private.app")
  _ = try await CloudSpeech.transcribe(Data(), for: profile, key: "test") { request in
    let body = String(decoding: try #require(request.httpBody), as: UTF8.self)
    let keywords = body.components(separatedBy: "name=\"keywords[]\"\r\n\r\n").dropFirst()
      .map { String($0.prefix(while: { !$0.isNewline })) }
    #expect(keywords == ["Öffentlich", "HyprVoice"])
    for secret in [
      "Private", "Alias", "Another", "Legacy", "Hyper Lives", "private.app", "Less", "More",
      "prompt",
    ] {
      #expect(!body.contains(secret))
    }
    return (Data(#"{"text":"OK"}"#.utf8), 200)
  }
}

@Test(arguments: [VoiceModel.groqWhisper, .groqTurbo])
func groqFitsOnlyWholeApprovedSpellingsIn224UTF8Bytes(_ model: VoiceModel) async throws {
  let long = String(repeating: "ü", count: 100)
  let profile = try config(
    """
    option("model", "\(model.rawValue)")
    \(dictionary)
    word("*", "\(long)", {}, {cloud=true})
    word("*", "OverBudget", {}, {cloud=true})
    """
  ).profile(for: "private.app")
  _ = try await CloudSpeech.transcribe(Data(), for: profile, key: "test") { request in
    let body = String(decoding: try #require(request.httpBody), as: UTF8.self)
    #expect(body.contains("name=\"prompt\"\r\n\r\nÖffentlich, HyprVoice, \(long)\r\n"))
    for secret in [
      "OverBudget", "Private", "Alias", "Another", "Legacy", "Hyper Lives", "private.app",
      "keywords",
    ] {
      #expect(!body.contains(secret))
    }
    return (Data(#"{"text":"OK"}"#.utf8), 200)
  }
}

@Test(.timeLimit(.minutes(1))) @MainActor
func realtimeReceivesOnlySafeKeywordsAndCorrectionOnlyTheRawTranscript() async throws {
  let peer = livePeer()
  let voice = try liveRuntime(peer)
  voice.settings = try config(
    """
    option("model", "openai-live")
    option("rewrite", "chatgpt")
    \(dictionary)
    word("*", "Not<Supported>", {}, {cloud=true})
    """)
  var corrected: [String] = []
  var inserted: [String] = []
  voice.proofreader = {
    { transcript, _ in
      corrected.append(transcript)
      return "Private Alias, Hyper Lives, Private Replace"
    }
  }
  voice.insert = { _, words in
    inserted.append(words)
    return true
  }
  try voice.hold(.start)
  try voice.hold(.stop)
  try await waitForVoice { voice.state.dictation.phase == .idle }
  let session = try #require(peer.messages.first?["session"] as? [String: Any])
  let audio = try #require(session["audio"] as? [String: Any])
  let input = try #require(audio["input"] as? [String: Any])
  let settings = try #require(input["transcription"] as? [String: Any])
  #expect(settings["keywords"] as? [String] == ["Öffentlich", "HyprVoice"])
  #expect(corrected == ["hyper voice"])
  #expect(inserted == ["PrivateName, HyprVoice, LegacyName"])
}

@Test(.timeLimit(.minutes(1))) @MainActor
func movingFocusWhileConnectingPreventsEvenTheKeywordMessage() async throws {
  let peer = livePeer()
  let voice = try liveRuntime(peer)
  voice.settings = try config("option('model', 'openai-live')\n" + dictionary)
  voice.target = { peer.connections.isEmpty ? focus() : focus(pid: 128002) }
  try voice.hold(.start)
  try voice.hold(.stop)
  try await waitForVoice { voice.state.dictation.phase == .idle }
  #expect(voice.state.failure == .noTarget)
  #expect(peer.connections.count == 1)
  #expect(peer.messages.isEmpty)
  #expect(peer.isClosed)
}
