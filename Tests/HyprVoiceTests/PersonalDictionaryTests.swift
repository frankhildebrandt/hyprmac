import Foundation
import HyprIPC
import HyprVoice
import Testing

func temporaryDictionary() -> URL {
  FileManager.default.temporaryDirectory.appending(path: UUID().uuidString + "/dictionary.json")
}

@Test @MainActor func personalWordsSurviveResetAndRestartAndStaySeparateFromLua() throws {
  let file = temporaryDictionary()
  defer { try? FileManager.default.removeItem(at: file.deletingLastPathComponent()) }
  let setup = VoiceSetup(dictionaryFile: file)
  let lua = try config(
    """
    word("*", "HyprVoice", {"Lua Voice"}, {cloud=true})
    word("editor", "Other", {"Lua Editor"})
    """)
  setup.settings = lua
  setup.overrides.locale = "es-ES"
  let word = try VoiceWord(bundle: "*", spelling: "HYPRVOICE", variants: ["Hyper Voice"])
  try setup.dictionary.save(word)
  setup.resetOverrides()
  #expect(
    setup.effective.profile(for: "editor").format("Hyper Voice Lua Editor") == "HYPRVOICE Other")
  #expect(setup.effective.profile(for: "mail").cloudWords.isEmpty)
  #expect(setup.settings.profile(for: "mail").cloudWords == ["HyprVoice"])

  let restarted = VoiceSetup(dictionaryFile: file)
  restarted.dictionary.reload()
  restarted.settings = lua
  #expect(restarted.dictionary.words == [word])
  #expect(restarted.effective.profile(for: "mail").format("Hyper Voice") == "HYPRVOICE")
  #expect(restarted.effective.profile(for: "mail").cloudWords.isEmpty)
}

@Test @MainActor func theDictionaryFileAndItsDirectoryAreOwnerOnlyAcrossWrites() throws {
  let file = temporaryDictionary()
  let directory = file.deletingLastPathComponent()
  defer { try? FileManager.default.removeItem(at: directory) }
  let setup = VoiceSetup(dictionaryFile: file)
  for spelling in ["First", "Second"] {
    try setup.dictionary.save(VoiceWord(bundle: "*", spelling: spelling))
    let folder = try FileManager.default.attributesOfItem(atPath: directory.path)
    let item = try FileManager.default.attributesOfItem(atPath: file.path)
    #expect(folder[.posixPermissions] as? Int == 0o700)
    #expect(item[.posixPermissions] as? Int == 0o600)
  }
}

@Test @MainActor func editingAWordReplacesItsScopeVariantsAndPermissionTogether() throws {
  let file = temporaryDictionary()
  defer { try? FileManager.default.removeItem(at: file.deletingLastPathComponent()) }
  let setup = VoiceSetup(dictionaryFile: file)
  let original = try VoiceWord(bundle: "*", spelling: "Old", variants: ["former"], cloud: true)
  try setup.dictionary.save(original)
  let first = setup.effective.profile(for: "editor")
  let updated = try VoiceWord(bundle: "editor", spelling: "New", variants: ["current"])
  try setup.dictionary.save(updated, replacing: original)
  setup.dictionary.reload()
  #expect(setup.dictionary.words == [updated])
  #expect(setup.effective.profile(for: "editor").format("former current") == "former New")
  #expect(setup.effective.profile(for: "mail").dictionaryWords.isEmpty)
  #expect(setup.effective.profile(for: "editor").cloudWords.isEmpty)
  #expect(first.cloudWords == ["Old"])
}

@Test @MainActor func deletingOnePersonalEntryRevealsItsLuaRuleWithoutDeletingOtherScopes() throws {
  let file = temporaryDictionary()
  defer { try? FileManager.default.removeItem(at: file.deletingLastPathComponent()) }
  let setup = VoiceSetup(dictionaryFile: file)
  setup.settings = try config(#"word("editor", "HyprVoice", {"Lua Alias"})"#)
  let editor = try VoiceWord(bundle: "editor", spelling: "HYPRVOICE", variants: ["App Alias"])
  let mail = try VoiceWord(bundle: "mail", spelling: "HYPRVOICE")
  try setup.dictionary.save(editor)
  try setup.dictionary.save(mail)
  try setup.dictionary.remove(editor)
  setup.dictionary.reload()
  #expect(setup.dictionary.words == [mail])
  #expect(
    setup.effective.profile(for: "editor").format("Lua Alias App Alias") == "HyprVoice App Alias")
}

@Test @MainActor func conflictingPersonalWordsNeverReplaceAnExistingEntryOrItsConsent() throws {
  let file = temporaryDictionary()
  defer { try? FileManager.default.removeItem(at: file.deletingLastPathComponent()) }
  let setup = VoiceSetup(dictionaryFile: file)
  let original = try VoiceWord(bundle: "*", spelling: "Private", variants: ["spoken"])
  try setup.dictionary.save(original)
  let next = try VoiceWord(bundle: "*", spelling: "Shared", variants: ["SPOKEN"], cloud: true)
  #expect(throws: CommandError.self) { try setup.dictionary.save(next) }
  setup.dictionary.reload()
  #expect(setup.dictionary.words == [original])
  #expect(setup.effective.profile(for: "editor").cloudWords.isEmpty)
}

@Test @MainActor func unreadableDictionaryBlocksWritesAndAllHintsButKeepsLocalFormatting() throws {
  let file = temporaryDictionary()
  defer { try? FileManager.default.removeItem(at: file.deletingLastPathComponent()) }
  let setup = VoiceSetup(dictionaryFile: file)
  let original = try VoiceWord(bundle: "*", spelling: "Local", cloud: true)
  try setup.dictionary.save(original)
  setup.settings = try config(#"word("*", "Lua", {}, {cloud=true})"#)
  let saved = try Data(contentsOf: file)
  let broken = Data("[{".utf8)
  try broken.write(to: file)
  setup.dictionary.reload()
  #expect(setup.effective.profile(for: "editor").format("local lua") == "Local Lua")
  #expect(setup.effective.profile(for: "editor").cloudWords.isEmpty)
  #expect(throws: (any Error).self) { try setup.dictionary.remove(original) }
  #expect(try Data(contentsOf: file) == broken)
  let restarted = VoiceSetup(dictionaryFile: file)
  restarted.settings = setup.settings
  restarted.dictionary.reload()
  #expect(restarted.effective.profile(for: "mail").cloudWords.isEmpty)
  #expect(throws: (any Error).self) { try restarted.dictionary.save(original) }
  #expect(try Data(contentsOf: file) == broken)
  try saved.write(to: file)
  setup.dictionary.reload()
  #expect(setup.effective.profile(for: "mail").cloudWords == ["Local", "Lua"])
}

@Test @MainActor func persistedWordsMustMeetTheSameValidationAsLuaBeforeTheyCanBeShared() throws {
  let file = temporaryDictionary()
  defer { try? FileManager.default.removeItem(at: file.deletingLastPathComponent()) }
  let setup = VoiceSetup(dictionaryFile: file)
  let original = try VoiceWord(bundle: "*", spelling: "Valid")
  try setup.dictionary.save(original)
  for entry in [
    #"{"bundle":"*","spelling":"bad\r\npart","variants":[],"cloud":true}"#,
    #"{"bundle":"*","spelling":"Hint","variants":["\t"],"cloud":true}"#,
    #"{"bundle":"*","spelling":"Hint","variants":[],"cloud":"true"}"#,
    #"{"bundle":"*","spelling":"Hint","variants":[],"cloud":true,"cloud":false}"#,
    #"{"bundle":"*","spelling":"Hint","variants":[],"cloud":true,"private":true}"#,
    #"{"bundle":"*","spelling":"Hint","variants":[],"cloud":true,}"#,
    #"{"bundle":"mail.*","spelling":"Hint","variants":[],"cloud":true}"#,
  ] {
    let data = Data("[\(entry)]".utf8)
    try data.write(to: file)
    setup.dictionary.reload()
    #expect(setup.dictionary.invalid)
    #expect(setup.dictionary.words == [original])
    #expect(setup.effective.profile(for: "any").cloudWords.isEmpty)
    #expect(throws: (any Error).self) { try setup.dictionary.remove(original) }
    #expect(try Data(contentsOf: file) == data)
  }
}

@Test @MainActor func quotesAndPunctuationInWordsStayLiteralInThePrivateFile() throws {
  let file = temporaryDictionary()
  defer { try? FileManager.default.removeItem(at: file.deletingLastPathComponent()) }
  let setup = VoiceSetup(dictionaryFile: file)
  let word = try VoiceWord(
    bundle: "*", spelling: #"App: "Text""#, variants: [#"\"cloud\":true"#, ",]", "a,b"],
    cloud: false)
  try setup.dictionary.save(word)
  setup.dictionary.reload()
  #expect(setup.dictionary.words == [word])
  #expect(!setup.dictionary.invalid)
  #expect(setup.effective.profile(for: "mail").cloudWords.isEmpty)
}

@Test @MainActor func aStaleEditorCannotRestoreRevokedConsentOrOverwriteBrokenData() throws {
  let file = temporaryDictionary()
  defer { try? FileManager.default.removeItem(at: file.deletingLastPathComponent()) }
  let first = VoiceSetup(dictionaryFile: file)
  let original = try VoiceWord(bundle: "*", spelling: "Name", cloud: true)
  try first.dictionary.save(original)
  let second = VoiceSetup(dictionaryFile: file)
  second.dictionary.reload()
  let revoked = try VoiceWord(bundle: "*", spelling: "Name")
  try first.dictionary.save(revoked, replacing: original)
  let other = try VoiceWord(bundle: "*", spelling: "Other")
  #expect(throws: (any Error).self) { try second.dictionary.save(other) }
  #expect(second.effective.profile(for: "any").cloudWords.isEmpty)
  first.dictionary.reload()
  #expect(first.dictionary.words == [revoked])
  let broken = Data("corrupt".utf8)
  try broken.write(to: file)
  #expect(throws: (any Error).self) { try first.dictionary.save(other) }
  #expect(try Data(contentsOf: file) == broken)
}

@Test @MainActor func theDictionaryRejectsLinksAndFilesAccessibleToOtherUsers() throws {
  let file = temporaryDictionary()
  let folder = file.deletingLastPathComponent()
  defer { try? FileManager.default.removeItem(at: folder) }
  let setup = VoiceSetup(dictionaryFile: file)
  let original = try VoiceWord(bundle: "*", spelling: "Name", cloud: true)
  try setup.dictionary.save(original)
  let manager = FileManager.default
  try manager.setAttributes([.posixPermissions: 0o644], ofItemAtPath: file.path)
  setup.dictionary.reload()
  #expect(setup.dictionary.invalid)
  #expect(setup.effective.profile(for: "any").cloudWords.isEmpty)
  try manager.setAttributes([.posixPermissions: 0o600], ofItemAtPath: file.path)
  let target = folder.appending(path: "other.json")
  try manager.moveItem(at: file, to: target)
  try manager.createSymbolicLink(at: file, withDestinationURL: target)
  setup.dictionary.reload()
  #expect(setup.dictionary.invalid)
  #expect(throws: (any Error).self) { try setup.dictionary.remove(original) }
  #expect(try manager.destinationOfSymbolicLink(atPath: file.path) == target.path)
}

@Test @MainActor func oversizedPrivateFilesCannotReplaceTheLastWorkingDictionary() throws {
  let file = temporaryDictionary()
  defer { try? FileManager.default.removeItem(at: file.deletingLastPathComponent()) }
  let setup = VoiceSetup(dictionaryFile: file)
  let original = try VoiceWord(bundle: "*", spelling: "Local")
  try setup.dictionary.save(original)
  try Data(("[]" + String(repeating: " ", count: 1_048_576)).utf8).write(to: file)
  setup.dictionary.reload()
  #expect(setup.dictionary.invalid)
  #expect(setup.dictionary.words == [original])
}

@Test @MainActor func mixedFavoriteAndLegacyEntriesStillRejectAmbiguousKeys() throws {
  let file = temporaryDictionary()
  defer { try? FileManager.default.removeItem(at: file.deletingLastPathComponent()) }
  let setup = VoiceSetup(dictionaryFile: file)
  try setup.dictionary.save(VoiceWord(bundle: "*", spelling: "Old"))
  let old = #"{"bundle":"*","spelling":"Old","variants":[],"cloud":false}"#
  let prefix = #"{"bundle":"*","spelling":"New","variants":[],"cloud":true,"favorite":"#
  for value in ["true", "false", "null", "1", #"true,"favorite":false"#, #"false,"other":true"#] {
    try Data("[\(old),\(prefix)\(value)}]".utf8).write(to: file)
    setup.dictionary.reload()
    let valid = ["true", "false"].contains(value)
    #expect(setup.dictionary.invalid == !valid)
    if valid {
      #expect(setup.dictionary.words.last?.favorite == (value == "true"))
      #expect(setup.dictionary.words.first?.favorite == nil)
    }
  }
}
