import Foundation
import HyprVoice
import Testing

@Test(.timeLimit(.minutes(1))) @MainActor
func revokingWhileTheUploadWaitsForItsTargetCheckRemovesTheKeyword() async throws {
  let voice = runtime()
  let revoked = try config(#"option("model","openai") word("*","Private")"#)
  voice.settings = try config(#"option("model","openai") word("*","Private",{}, {cloud=true})"#)
  voice.cloudKey = { _ in "test" }
  voice.cloudSend = { request in
    let body = String(decoding: try #require(request.httpBody), as: UTF8.self)
    #expect(!body.contains("keywords[]"))
    return (Data(#"{"text":"private"}"#.utf8), 200)
  }
  var inserted: [String] = []
  voice.insert = { _, words in
    inserted.append(words)
    return true
  }
  try voice.hold(.start)
  voice.target = { [weak voice] in
    voice?.settings = revoked
    return focus()
  }
  try voice.hold(.stop)
  try await waitForVoice { voice.state.dictation.phase == .idle }
  #expect(inserted == ["Private"])
}

@Test(.timeLimit(.minutes(1))) @MainActor
func revokingDuringTheLiveTargetCheckRemovesTheKeywordButKeepsTheLocalRule() async throws {
  let peer = livePeer()
  let voice = try liveRuntime(peer)
  let revoked = try config(#"option("model","openai-live")"#)
  voice.settings = try config(
    #"option("model","openai-live") word("*","HyprVoice",{"hyper voice"}, {cloud=true})"#)
  voice.target = { [weak voice] in
    if !peer.connections.isEmpty { voice?.settings = revoked }
    return focus()
  }
  var inserted: [String] = []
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
  let speech = try #require(input["transcription"] as? [String: Any])
  #expect(speech["keywords"] == nil)
  #expect(inserted == ["HyprVoice"])
}

@Test(.timeLimit(.minutes(1))) @MainActor
func deferredFileChangesDuringTheFocusCheckCannotLeakARevokedSpelling() async throws {
  let file = temporaryDictionary()
  let directory = file.deletingLastPathComponent()
  defer { try? FileManager.default.removeItem(at: directory) }
  let setup = VoiceSetup(dictionaryFile: file)
  try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false)
  let lua = directory.appending(path: "config.lua")
  try #"option("model","openai") word("*","Personal",{}, {cloud=true})"#
    .write(to: lua, atomically: true, encoding: .utf8)
  try setup.loadConfiguration(lua)
  let voice = runtime()
  voice.settings = setup.effective
  voice.cloudKey = { _ in "test" }
  voice.cloudSend = { request in
    let body = String(decoding: try #require(request.httpBody), as: UTF8.self)
    #expect(!body.contains("keywords[]"))
    return (Data(#"{"text":"personal"}"#.utf8), 200)
  }
  var inserted = false
  voice.insert = { _, _ in
    inserted = true
    return true
  }
  try voice.hold(.start)
  voice.target = {
    do {
      try #"word("*","Personal")"#.write(to: lua, atomically: true, encoding: .utf8)
    } catch { Issue.record(error) }
    return focus()
  }
  try voice.hold(.stop)
  try await waitForVoice { voice.state.dictation.phase == .idle }
  #expect(inserted)
}

@Test(.timeLimit(.minutes(1))) @MainActor
func togglingAGroqFavoriteLeavesApprovedOpenAIKeywordsAlone() async throws {
  let voice = runtime()
  voice.settings = try config(#"option("model","openai") word("*","Code",{}, {cloud=true})"#)
  voice.cloudKey = { _ in "example" }
  voice.cloudSend = { request in
    let body = String(decoding: try #require(request.httpBody), as: UTF8.self)
    #expect(body.contains("name=\"keywords[]\"\r\n\r\nCode\r\n"))
    return (Data(#"{"text":"Done"}"#.utf8), 200)
  }
  voice.insert = { _, _ in true }
  try voice.hold(.start)
  voice.settings = try config(
    #"option("model","openai") word("*","Code",{}, {cloud=true,favorite=true})"#)
  try voice.hold(.stop)
  try await waitForVoice { voice.state.dictation.phase == .idle }
}

@Test(.timeLimit(.minutes(1)), arguments: [VoiceModel.groqWhisper, .groqTurbo]) @MainActor
func groqKeepsOnlyContinuouslyApprovedSpellingsWhenEditingFavorites(_ model: VoiceModel)
  async throws
{
  let voice = runtime()
  voice.settings = try config(
    """
    option("model", "\(model.rawValue)")
    word("*", "First", {}, {cloud=true})
    word("*", "Code", {}, {cloud=true})
    word("*", "Removed", {}, {cloud=true})
    """)
  voice.cloudKey = { _ in "example" }
  voice.cloudSend = { request in
    let body = String(decoding: try #require(request.httpBody), as: UTF8.self)
    #expect(body.contains("name=\"prompt\"\r\n\r\nFirst, Code\r\n--"))
    return (Data(#"{"text":"Done"}"#.utf8), 200)
  }
  voice.insert = { _, _ in true }
  try voice.hold(.start)
  voice.settings = try config(
    """
    option("model", "\(model.rawValue)")
    word("*", "First", {"One"}, {cloud=true})
    word("*", "Code", {}, {cloud=true, favorite=true})
    word("*", "Removed")
    word("*", "New", {}, {cloud=true})
    """)
  try voice.hold(.stop)
  try await waitForVoice { voice.state.dictation.phase == .idle }
  #expect(voice.state.failure == nil)
}
