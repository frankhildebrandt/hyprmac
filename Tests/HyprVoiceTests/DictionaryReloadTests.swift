import Foundation
import HyprIPC
import HyprVoice
import Synchronization
import Testing

@Test @MainActor func failedLuaReloadPreservesLocalRulesAndPausesBothSourcesOfCloudHints() throws {
  let file = temporaryDictionary()
  let directory = file.deletingLastPathComponent()
  defer { try? FileManager.default.removeItem(at: directory) }
  let setup = VoiceSetup(dictionaryFile: file)
  try setup.dictionary.save(VoiceWord(bundle: "*", spelling: "Local", cloud: true))
  let original = try Data(contentsOf: file)
  let lua = directory.appending(path: "config.lua")
  let valid = #"word("*", "Lua", {"spoken"}, {cloud=true})"#
  try valid.write(to: lua, atomically: true, encoding: .utf8)
  try setup.loadConfiguration(lua)
  #expect(setup.effective.profile(for: "any").cloudWords == ["Local", "Lua"])
  let broken = #"word("*", "Private", {}, {cloud="true"})"#
  try broken.write(to: lua, atomically: true, encoding: .utf8)
  #expect(throws: CommandError.self) { try setup.loadConfiguration(lua) }
  #expect(setup.effective.profile(for: "any").cloudWords.isEmpty)
  #expect(setup.effective.profile(for: "any").format("local spoken") == "Local Lua")
  #expect(try Data(contentsOf: file) == original)
  #expect(try String(contentsOf: lua, encoding: .utf8) == broken)
  try "word('*', 'New')".write(to: lua, atomically: true, encoding: .utf8)
  try setup.loadConfiguration(lua)
  #expect(setup.effective.profile(for: "any").cloudWords == ["Local"])
  #expect(setup.effective.profile(for: "any").dictionaryWords == ["Local", "New"])
}

@Test(.timeLimit(.minutes(1)), arguments: [VoiceModel.openai, .groqWhisper, .groqTurbo])
@MainActor func aLiveRevocationRestrictsTheUploadButPreservesTheLocalSnapshot(
  _ model: VoiceModel
) async throws {
  let file = temporaryDictionary()
  defer { try? FileManager.default.removeItem(at: file.deletingLastPathComponent()) }
  let setup = VoiceSetup(dictionaryFile: file)
  let original = try VoiceWord(
    bundle: "*", spelling: "HyprVoice", variants: ["spoken"], cloud: true)
  try setup.dictionary.save(original)
  let watch = try setup.watchDictionary()
  defer { watch.stop() }
  setup.settings = try config("option('model', '\(model.rawValue)')")
  let voice = runtime()
  voice.settings = setup.effective
  voice.cloudKey = { _ in "test" }
  let bodies = Mutex<[String]>([])
  voice.cloudSend = { request in
    let body = String(decoding: try #require(request.httpBody), as: UTF8.self)
    bodies.withLock { $0.append(body) }
    return (Data(#"{"text":"spoken"}"#.utf8), 200)
  }
  var inserted: [String] = []
  voice.insert = { _, words in
    inserted.append(words)
    return true
  }
  try voice.hold(.start)
  let editor = VoiceSetup(dictionaryFile: file)
  editor.dictionary.reload()
  try editor.dictionary.save(
    VoiceWord(bundle: "*", spelling: "HyprVoice", variants: ["new"]), replacing: original)
  try await waitForVoice { setup.effective.profile(for: "any").cloudWords.isEmpty }
  voice.settings = setup.effective
  try voice.hold(.stop)
  try await waitForVoice { voice.state.dictation.phase == .idle }
  try voice.hold(.start)
  try voice.hold(.stop)
  try await waitForVoice { voice.state.dictation.phase == .idle }
  let requests = bodies.withLock { $0 }
  try #require(requests.count == 2)
  #expect(!requests[0].contains("HyprVoice"))
  #expect(!requests[1].contains("HyprVoice"))
  #expect(!requests[1].contains("keywords[]"))
  #expect(!requests[1].contains("prompt"))
  #expect(inserted == ["HyprVoice", "spoken"])
}

@Test @MainActor func changedFilePermissionsPauseAndResumeHintsEvenWithIdenticalContent()
  async throws
{
  let file = temporaryDictionary()
  defer { try? FileManager.default.removeItem(at: file.deletingLastPathComponent()) }
  let setup = VoiceSetup(dictionaryFile: file)
  try setup.dictionary.save(VoiceWord(bundle: "*", spelling: "HyprVoice", cloud: true))
  let watch = try setup.watchDictionary()
  defer { watch.stop() }
  for mode in [0o644, 0o600] {
    try FileManager.default.setAttributes([.posixPermissions: mode], ofItemAtPath: file.path)
    let unsafe = mode == 0o644
    for _ in 0..<80 where setup.dictionary.invalid != unsafe {
      try await Task.sleep(for: .milliseconds(25))
    }
    #expect(setup.dictionary.invalid == unsafe)
    #expect(setup.effective.profile(for: "any").cloudWords.isEmpty == unsafe)
  }
}

@Test(.timeLimit(.minutes(1)), arguments: ["revoke", "invalid", "personal"])
@MainActor func theUploadRechecksDiskBeforeADeferredReload(_ change: String) async throws {
  let file = temporaryDictionary()
  let directory = file.deletingLastPathComponent()
  defer { try? FileManager.default.removeItem(at: directory) }
  let setup = VoiceSetup(dictionaryFile: file)
  let personal = try VoiceWord(bundle: "*", spelling: "Personal", cloud: true)
  try setup.dictionary.save(personal)
  let lua = directory.appending(path: "config.lua")
  try """
  option("model", "openai")
  word("*", "Revoked", {"spoken"}, {cloud=true})
  word("*", "Retained", {}, {cloud=true})
  """.write(to: lua, atomically: true, encoding: .utf8)
  try setup.loadConfiguration(lua)
  let voice = runtime()
  voice.settings = setup.effective
  voice.cloudKey = { _ in "test" }
  voice.cloudSend = { request in
    let body = String(decoding: try #require(request.httpBody), as: UTF8.self)
    #expect(body.contains("Revoked") == (change == "personal"))
    #expect(body.contains("Retained") == (change != "invalid"))
    #expect(body.contains("Personal") == (change == "revoke"))
    #expect(!body.contains("New"))
    return (Data(#"{"text":"spoken"}"#.utf8), 200)
  }
  var inserted: [String] = []
  voice.insert = { _, words in
    inserted.append(words)
    return true
  }
  try voice.hold(.start)
  if change == "personal" {
    try setup.dictionary.remove(personal)
  } else {
    let source =
      change == "invalid"
      ? "word("
      : """
      option("model", "openai")
      word("*", "New", {"spoken"}, {cloud=true})
      word("*", "Retained", {}, {cloud=true})
      """
    try source.write(to: lua, atomically: true, encoding: .utf8)
  }
  try voice.hold(.stop)
  try await waitForVoice { voice.state.dictation.phase == .idle }
  #expect(inserted == ["Revoked"])
}

@Test(.timeLimit(.minutes(1))) @MainActor
func realtimeRechecksConsentAfterTheHandshakeButNeverAddsNewHints() async throws {
  let file = temporaryDictionary()
  let directory = file.deletingLastPathComponent()
  defer { try? FileManager.default.removeItem(at: directory) }
  let setup = VoiceSetup(dictionaryFile: file)
  try setup.dictionary.save(VoiceWord(bundle: "*", spelling: "Retained", cloud: true))
  let lua = directory.appending(path: "config.lua")
  let original = "option('model','openai-live') word('*','Removed',{}, {cloud=true})"
  try original.write(to: lua, atomically: true, encoding: .utf8)
  try setup.loadConfiguration(lua)
  let peer = livePeer()
  let voice = try liveRuntime(peer)
  voice.settings = setup.effective
  voice.connectLive = { request in
    do {
      try original.replacingOccurrences(of: "Removed", with: "New")
        .write(to: lua, atomically: true, encoding: .utf8)
    } catch { Issue.record(error) }
    return peer.connect(request)
  }
  voice.insert = { _, _ in true }
  try voice.hold(.start)
  try voice.hold(.stop)
  try await waitForVoice { voice.state.dictation.phase == .idle }
  let session = try #require(peer.messages.first?["session"] as? Message)
  let audio = try #require(session["audio"] as? Message)
  let input = try #require(audio["input"] as? Message)
  let speech = try #require(input["transcription"] as? Message)
  #expect(speech["keywords"] as? [String] == ["Retained"])
}

@Test(.timeLimit(.minutes(1))) @MainActor
func theDictionaryWatcherRestoresAPrivateRuntimeDirectoryAfterDeletion() async throws {
  let file = temporaryDictionary()
  let directory = file.deletingLastPathComponent()
  defer { try? FileManager.default.removeItem(at: directory) }
  let setup = VoiceSetup(dictionaryFile: file)
  try setup.dictionary.save(VoiceWord(bundle: "*", spelling: "HyprVoice"))
  let watch = try setup.watchDictionary()
  defer { watch.stop() }

  try FileManager.default.removeItem(at: directory)
  try await waitForVoice { setup.dictionary.words.isEmpty }
  let folder = try FileManager.default.attributesOfItem(atPath: directory.path)
  #expect(folder[.posixPermissions] as? Int == 0o700)
}

@Test(.timeLimit(.minutes(1))) @MainActor
func aPersonalHintReachesTheSelectedModelWithoutALuaFile() async throws {
  let file = temporaryDictionary()
  let directory = file.deletingLastPathComponent()
  defer { try? FileManager.default.removeItem(at: directory) }
  let setup = VoiceSetup(dictionaryFile: file)
  let lua = directory.appending(path: "absent.lua")
  try setup.loadConfiguration(lua)
  setup.overrides.model = .openai
  try setup.dictionary.save(VoiceWord(bundle: "*", spelling: "HyprVoice", cloud: true))
  let voice = runtime()
  voice.settings = setup.effective
  voice.cloudKey = { _ in "test" }
  voice.cloudSend = { request in
    let body = String(decoding: try #require(request.httpBody), as: UTF8.self)
    #expect(body.contains("name=\"keywords[]\"\r\n\r\nHyprVoice\r\n"))
    return (Data(#"{"text":"OK"}"#.utf8), 200)
  }
  var inserted = ""
  voice.insert = { _, words in
    inserted = words
    return true
  }
  try voice.hold(.start)
  try voice.hold(.stop)
  try await waitForVoice { voice.state.dictation.phase == .idle }
  #expect(inserted == "OK")
  #expect(!FileManager.default.fileExists(atPath: lua.path))
}
