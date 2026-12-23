import Foundation
import HyprIPC
import HyprVoice
import Testing

@Test @MainActor func theSocketProposesPersonalChangesWithoutReturningAnyWordOrTarget() async throws
{
  let session = UUID()
  let directory = Endpoint.voice.directory(session: session)
  defer { try? FileManager.default.removeItem(at: directory) }
  let setup = VoiceSetup(dictionaryFile: directory.appending(path: "dictionary.json"))
  let voice = runtime()
  voice.propose = { try setup.offer($0) }
  voice.hasProposal = { setup.proposal != nil }
  let server = try voice.listen(session: session)
  defer { server.stop() }
  func request(_ method: String, _ params: Message = [:]) async throws -> String {
    let line = try Wire.encode(["jsonrpc": "2.0", "id": 9, "method": method, "params": params])
    return try await Endpoint.voice.exchange(line, session: session)
  }
  let fields: Message = [
    "target": "secret.app", "spelling": "PrivateName", "variants": #"["hidden alias"]"#,
    "sharing": "local",
  ]
  let pending = try await request("voice.word.set", fields)
  #expect(pending == #"{"id":9,"jsonrpc":"2.0","result":{"confirmationRequired":true}}"#)
  #expect(setup.dictionary.words.isEmpty)
  let status = try await request("voice.status")
  #expect(status.contains(#""confirmationRequired":true"#))
  #expect(!status.contains("PrivateName") && !status.contains("secret.app"))
  let repeated = try await request("voice.word.set", fields)
  #expect(repeated.contains("error"))
  #expect(!repeated.contains("hidden alias"))
  setup.acceptChange()
  let profile = setup.effective.profile(for: "secret.app")
  #expect(profile.format("hidden alias") == "PrivateName")
  #expect(profile.cloudWords.isEmpty)
  let after = try await request("voice.status")
  #expect(after.contains(#""confirmationRequired":false"#))
  #expect(!after.contains("PrivateName") && !after.contains("secret.app"))
}

@Test @MainActor func aCloudProposalNeedsSeparateLocalConsentForThatWord() throws {
  let file = temporaryDictionary()
  defer { try? FileManager.default.removeItem(at: file.deletingLastPathComponent()) }
  let setup = VoiceSetup(dictionaryFile: file)
  let request = ["voice.word.set", "*", "Shared", #"["spoken"]"#, "cloud"]
  try setup.offer(request)
  #expect(setup.dictionary.words.isEmpty)
  #expect(!setup.acceptChange())
  #expect(setup.dictionary.words.isEmpty)
  #expect(setup.proposal != nil)
  #expect(setup.acceptChange(shareWord: true))
  #expect(setup.proposal == nil)
  #expect(setup.effective.profile(for: "any").cloudWords == ["Shared"])
  try setup.offer(["voice.word.set", "*", "Second", "[]", "cloud"])
  setup.proposal = nil
  setup.acceptChange(shareWord: true)
  #expect(setup.effective.profile(for: "any").cloudWords == ["Shared"])
}

@Test @MainActor func settingAnExistingWordLocallyReplacesVariantsAndRevokesItsPermission() throws {
  let file = temporaryDictionary()
  defer { try? FileManager.default.removeItem(at: file.deletingLastPathComponent()) }
  let setup = VoiceSetup(dictionaryFile: file)
  let original = try VoiceWord(
    bundle: "mail", spelling: "Name", variants: ["old"], cloud: true, favorite: true)
  try setup.dictionary.save(original)
  try setup.offer(["voice.word.set", "mail", "NAME", #"["new"]"#, "local"])
  #expect(setup.dictionary.words == [original])
  #expect(setup.acceptChange(shareWord: true))
  setup.dictionary.reload()
  #expect(setup.dictionary.words.first?.favorite == true)
  let mail = setup.effective.profile(for: "mail")
  #expect(mail.format("old new") == "old NAME")
  #expect(mail.cloudWords.isEmpty)
}

@Test @MainActor func removalDoesNotDiscloseWhetherAWordExistsOrAlterLua() async throws {
  let session = UUID()
  let directory = Endpoint.voice.directory(session: session)
  defer { try? FileManager.default.removeItem(at: directory) }
  let setup = VoiceSetup(dictionaryFile: directory.appending(path: "dictionary.json"))
  let voice = runtime()
  voice.propose = { try setup.offer($0) }
  let server = try voice.listen(session: session)
  defer { server.stop() }
  setup.settings = try config("word('mail', 'LuaWord')")
  let original = try VoiceWord(bundle: "mail", spelling: "Private")
  try setup.dictionary.save(original)
  for spelling in ["Missing", "LuaWord", "Private"] {
    let line = try Wire.encode([
      "jsonrpc": "2.0", "id": 9, "method": "voice.word.remove",
      "params": ["target": "mail", "spelling": spelling],
    ])
    let response = try await Endpoint.voice.exchange(line, session: session)
    #expect(response == #"{"id":9,"jsonrpc":"2.0","result":{"confirmationRequired":true}}"#)
    #expect(setup.dictionary.words == [original])
    let confirmed = setup.acceptChange()
    #expect(confirmed == (spelling == "Private"))
    setup.proposal = nil
  }
  #expect(setup.dictionary.words.isEmpty)
  #expect(setup.effective.profile(for: "mail").dictionaryWords == ["LuaWord"])
}

@Test @MainActor func eachCloudConfirmationHasAFreshIdentityWithoutPersonalInformation() throws {
  let setup = VoiceSetup(dictionaryFile: temporaryDictionary())
  let args = ["voice.word.set", "private.app", "PrivateName", "[]", "cloud"]
  try setup.offer(args)
  let first = try #require(setup.proposal?.id)
  setup.proposal = nil
  try setup.offer(args)
  let second = try #require(setup.proposal?.id)
  #expect(first != second)
  #expect(!first.contains("PrivateName") && !first.contains("private.app"))
}

@Test @MainActor func favoriteRequestsChangeOnlyAnExistingEntryAfterConfirmation() throws {
  let file = temporaryDictionary()
  defer { try? FileManager.default.removeItem(at: file.deletingLastPathComponent()) }
  let setup = VoiceSetup(dictionaryFile: file)
  let original = try VoiceWord(bundle: "*", spelling: "Code", variants: ["spoken"], cloud: true)
  let args = ["voice.word.favorite", "*", "code", "on"]
  try setup.offer(args)
  #expect(!setup.acceptChange())
  setup.proposal = nil
  try setup.dictionary.save(original)
  try setup.offer(args)
  #expect(setup.dictionary.words == [original])
  #expect(setup.acceptChange())
  setup.dictionary.reload()
  let updated = try #require(setup.dictionary.words.first)
  #expect(updated.favorite == true)
  #expect(updated.cloud && updated.variants == ["spoken"] && updated.spelling == "Code")
  try setup.offer(["voice.word.favorite", "*", "code", "off"])
  #expect(setup.acceptChange())
  #expect(setup.dictionary.words.first?.favorite != true)
}
