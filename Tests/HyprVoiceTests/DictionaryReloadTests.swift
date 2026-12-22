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
@MainActor func aLiveRevocationAffectsTheNextDictationOnly(_ model: VoiceModel) async throws {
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
  #expect(requests[0].contains("HyprVoice"))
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
