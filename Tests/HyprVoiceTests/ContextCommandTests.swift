import Foundation
import HyprConfig
import HyprIPC
import HyprVoice
import Testing

@Test @MainActor func contextRequestsAlwaysNeedAnExplicitLocalDecisionForOneBundle() async throws {
  let dictionary = temporaryDictionary()
  defer { try? FileManager.default.removeItem(at: dictionary.deletingLastPathComponent()) }
  let setup = VoiceSetup(dictionaryFile: dictionary)
  setup.settings = try config("app('editor', {context='off'})")
  let voice = runtime()
  let session = UUID()
  defer { try? FileManager.default.removeItem(at: Endpoint.voice.directory(session: session)) }
  let server = try voice.listen(session: session)
  defer { server.stop() }
  voice.propose = { try setup.offer($0) }
  voice.hasProposal = { setup.proposal != nil }
  func request(_ bundle: String, _ mode: String) async throws -> Message {
    let params = ["bundle": bundle, "mode": mode]
    let line = try Wire.encode([
      "jsonrpc": "2.0", "id": 17, "method": "voice.context", "params": params,
    ])
    return try Wire.decode(await Endpoint.voice.exchange(line, session: session))
  }
  for (bundle, mode) in [("*", "cloud"), ("editor", "on"), ("", "off")] {
    let invalid = try await request(bundle, mode)
    #expect(invalid["error"] != nil)
    #expect(setup.proposal == nil)
  }
  let start = try await request("editor", "cloud")
  let pending = try #require(start["result"] as? Message)
  #expect(Set(pending.keys) == ["confirmationRequired"])
  #expect(pending["confirmationRequired"] as? Bool == true)
  #expect(setup.effective.profile(for: "editor").context == .off)
  #expect(!FileManager.default.fileExists(atPath: dictionary.path))
  let second = try await request("another", "cloud")
  #expect(second["error"] != nil)
  setup.proposal = nil
  #expect(setup.effective.profile(for: "editor").context == .off)
  for (mode, expected) in [("cloud", FieldContext.cloud), ("local", .local), ("lua", .off)] {
    let reply = try await request("editor", mode)
    try #require(reply["error"] == nil)
    let before = setup.effective.profile(for: "editor").context
    #expect(before != expected)
    setup.acceptChange(shareContext: expected == .cloud)
    #expect(setup.effective.profile(for: "editor").context == expected)
    #expect(setup.effective.profile(for: "another").context == .local)
    #expect(setup.proposal == nil)
  }
}

@Test(arguments: [VoiceModel.openai, .groqWhisper, .groqTurbo, .openaiLive])
@MainActor func remoteRequestsExplainWhoWillReceiveTheFieldExcerpt(_ model: VoiceModel) throws {
  let voice = runtime()
  voice.settings = try config(
    "app('private.app', {model='\(model.rawValue)', context='cloud'})")
  let field = contextField(voice, "Private text")
  field.onRead = { Issue.record("A client must not sample a field without confirmation") }
  let acknowledgement = try voice.execute(.start, remote: true)
  let caption = voice.state.caption(AppText(.en))
  let provider = model == .openai || model == .openaiLive ? "OpenAI" : "Groq"
  #expect(caption.contains(provider))
  #expect(caption.contains("cursor"))
  #expect(caption.contains("500"))
  #expect(acknowledgement.count == 1)
  #expect(acknowledgement["confirmationRequired"] as? Bool == true)
  try voice.execute(.cancel)
}

@Test(arguments: ["cloud", "lua"]) @MainActor
func grantingCloudContextRequiresSeparateConsentEvenWhenRestoringLua(mode: String) throws {
  let dictionary = temporaryDictionary()
  defer { try? FileManager.default.removeItem(at: dictionary.deletingLastPathComponent()) }
  let setup = VoiceSetup(dictionaryFile: dictionary)
  setup.settings = try config("app('editor', {context='cloud'})")
  try setup.contexts.set(.off, for: "editor")
  try setup.offer(["voice.context", "editor", mode])
  #expect(!setup.acceptChange(shareWord: true))
  #expect(setup.proposal != nil)
  #expect(setup.effective.profile(for: "editor").context == .off)
  #expect(setup.acceptChange(shareContext: true))
  #expect(setup.effective.profile(for: "editor").context == .cloud)
}

@Test @MainActor func repeatedFieldRequestsAlwaysNeedAFreshAppDecision() throws {
  let setup = VoiceSetup(dictionaryFile: temporaryDictionary())
  let args = ["voice.context", "sensitive.app", "cloud"]
  try setup.offer(args)
  let first = try #require(setup.proposal?.id)
  setup.proposal = nil
  try setup.offer(args)
  let second = try #require(setup.proposal?.id)
  #expect(first != second)
  #expect(!first.contains("sensitive.app"))
}
