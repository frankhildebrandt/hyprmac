import Foundation
import HyprIPC
import HyprVoice
import Testing

@Test @MainActor func contextChoicesPersistPerAppWithoutChangingLuaOrTheDictionary() throws {
  let dictionary = temporaryDictionary()
  let directory = dictionary.deletingLastPathComponent()
  defer { try? FileManager.default.removeItem(at: directory) }
  let setup = VoiceSetup(dictionaryFile: dictionary)
  try setup.dictionary.save(VoiceWord(bundle: "*", spelling: "HyprVoice"))
  let original = try Data(contentsOf: dictionary)
  let lua = directory.appending(path: "config.lua")
  let rules = "app('private.app', {context='off'})"
  try rules.write(to: lua, atomically: true, encoding: .utf8)
  try setup.loadConfiguration(lua)
  try setup.contexts.set(.cloud, for: "private.app")
  #expect(setup.effective.profile(for: "private.app").context == .cloud)
  #expect(setup.effective.profile(for: "another").context == .local)
  setup.resetOverrides()
  #expect(setup.effective.profile(for: "private.app").context == .cloud)
  let next = VoiceSetup(dictionaryFile: dictionary)
  try next.loadConfiguration(lua)
  #expect(next.effective.profile(for: "private.app").context == .cloud)
  #expect(try Data(contentsOf: dictionary) == original)
  #expect(try String(contentsOf: lua, encoding: .utf8) == rules)
  try next.contexts.set(nil, for: "private.app")
  #expect(next.effective.profile(for: "private.app").context == .off)
}

@Test @MainActor func contextChoicesRejectNonSpecificAppsAndInvalidFilesFailClosed() throws {
  let dictionary = temporaryDictionary()
  let directory = dictionary.deletingLastPathComponent()
  defer { try? FileManager.default.removeItem(at: directory) }
  let setup = VoiceSetup(dictionaryFile: dictionary)
  for bundle in ["", "*", "com.example.*", " mail", "mail\n", String(repeating: "a", count: 257)] {
    #expect(throws: CommandError.self) { try setup.contexts.set(.cloud, for: bundle) }
  }
  try setup.contexts.set(.cloud, for: "editor")
  let lua = directory.appending(path: "config.lua")
  try "app('lua.app', {context='cloud'})".write(to: lua, atomically: true, encoding: .utf8)
  let file = directory.appending(path: "field-context.json")
  let attributes = try FileManager.default.attributesOfItem(atPath: file.path)
  #expect((attributes[.posixPermissions] as? Int) == 0o600)
  try Data(#"{"*":"cloud"}"#.utf8).write(to: file)
  try setup.loadConfiguration(lua)
  #expect(setup.contexts.invalid)
  #expect(setup.effective.profile(for: "editor").context == .off)
  #expect(setup.effective.profile(for: "lua.app").context == .off)
  #expect(throws: (any Error).self) { try setup.contexts.set(.cloud, for: "editor") }
}

@Test(.timeLimit(.minutes(1)), arguments: ["lua", "personal", "changedModel", "invalid"])
@MainActor func contextConsentIsRecheckedBeforeReadingEvenWhenReloadIsDeferred(_ change: String)
  async throws
{
  let dictionary = temporaryDictionary()
  let directory = dictionary.deletingLastPathComponent()
  defer { try? FileManager.default.removeItem(at: directory) }
  let setup = VoiceSetup(dictionaryFile: dictionary)
  let lua = directory.appending(path: "config.lua")
  let rule = "app('private.app', {model='openai', context='cloud'})"
  try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
  try rule.write(to: lua, atomically: true, encoding: .utf8)
  try setup.loadConfiguration(lua)
  let voice = runtime()
  voice.settings = setup.effective
  voice.cloudKey = { _ in "test" }
  let field = contextField(voice, "Private text")
  field.onRead = { Issue.record("The permission no longer applies") }
  voice.cloudSend = { request in
    let body = String(decoding: try #require(request.httpBody), as: UTF8.self)
    #expect(!body.contains("Private text"))
    #expect(!body.contains("prompt"))
    return (Data(#"{"text":"OK"}"#.utf8), 200)
  }
  var inserted = ""
  voice.insert = { _, words in
    inserted = words
    return true
  }
  try voice.hold(.start)
  if change == "personal" {
    try setup.contexts.set(.off, for: "private.app")
  } else {
    let source =
      switch change {
      case "lua": rule.replacingOccurrences(of: "cloud", with: "off")
      case "changedModel": rule.replacingOccurrences(of: "openai", with: "apple")
      default: "app("
      }
    try source.write(to: lua, atomically: true, encoding: .utf8)
  }
  try voice.hold(.stop)
  try await waitForVoice { voice.state.dictation.phase == .idle }
  #expect(inserted == "OK")
}

@Test(.timeLimit(.minutes(1))) @MainActor
func externalContextChangesReachTheActiveSettingsAndDoNotTouchWordPermissions() async throws {
  let dictionary = temporaryDictionary()
  let directory = dictionary.deletingLastPathComponent()
  defer { try? FileManager.default.removeItem(at: directory) }
  let setup = VoiceSetup(dictionaryFile: dictionary)
  try setup.dictionary.save(VoiceWord(bundle: "*", spelling: "HyprVoice", cloud: true))
  let watch = try setup.watchContexts()
  defer { watch.stop() }
  let editor = VoiceSetup(dictionaryFile: dictionary)
  for mode in [FieldContext.cloud, .off, .local] {
    try editor.contexts.set(mode, for: "editor")
    try await waitForVoice { setup.effective.profile(for: "editor").context == mode }
    #expect(setup.effective.profile(for: "editor").cloudWords == ["HyprVoice"])
  }
}

@Test(
  arguments: [
    #"{"editor":"cloud","editor":"off"}"#,
    #"{"editor":"cloud","edit\u006fr":"local"}"#,
    #"{"editor":"cloud",}"#,
  ])
@MainActor func ambiguousAppGrantsDisableFieldReadsAndCannotBeOverwritten(_ json: String) throws {
  let dictionary = temporaryDictionary()
  let directory = dictionary.deletingLastPathComponent()
  defer { try? FileManager.default.removeItem(at: directory) }
  let setup = VoiceSetup(dictionaryFile: dictionary)
  try setup.contexts.set(.cloud, for: "editor")
  let file = directory.appending(path: "field-context.json")
  try Data(json.utf8).write(to: file)
  try setup.loadConfiguration(directory.appending(path: "config.lua"))
  #expect(setup.contexts.invalid)
  #expect(setup.effective.profile(for: "editor").context == .off)
  #expect(throws: (any Error).self) { try setup.contexts.set(.cloud, for: "other") }
  #expect(try String(contentsOf: file, encoding: .utf8) == json)
}

@Test @MainActor func aDamagedContextFileNeedsAttentionAndIsNamedInTheRefusal() throws {
  let dictionary = temporaryDictionary()
  let directory = dictionary.deletingLastPathComponent()
  defer { try? FileManager.default.removeItem(at: directory) }
  let setup = VoiceSetup(dictionaryFile: dictionary)
  try setup.contexts.set(.off, for: "editor")
  let lua = directory.appending(path: "config.lua")
  try setup.loadConfiguration(lua)
  #expect(setup.faultyPage == nil)
  try Data("damaged".utf8).write(to: directory.appending(path: "field-context.json"))
  try setup.loadConfiguration(lua)
  #expect(setup.faultyPage == .fieldContext)
  let refusal = #expect(throws: CommandError.self) {
    try setup.offer(["voice.context", "editor", "local"])
  }
  #expect(refusal?.message == "Check ~/.hyprvoice/field-context.json")
}
