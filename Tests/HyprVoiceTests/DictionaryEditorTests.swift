import Foundation
import HyprIPC
import HyprVoice
import Testing

@Test func aNewEntryDefaultsToAllAppsAndLocalCorrectionWithOneVariantPerLine() throws {
  var draft = WordDraft()
  #expect(draft.word == nil)
  draft.spelling = "HyprVoice"
  draft.variants = "Hyper Voice\nHyper-Voice\n\n HyperVoice "
  let expected = try VoiceWord(
    bundle: "*", spelling: "HyprVoice", variants: ["Hyper Voice", "Hyper-Voice", "HyperVoice"])
  #expect(draft.word == expected)
}

@Test func choosingOneAppRequiresAnExactBundleAndCannotSilentlyBecomeGlobal() throws {
  var draft = WordDraft()
  draft.spelling = "HyprVoice"
  draft.allApps = false
  for invalid in ["", " ", "*", "com.example.*", "not a bundle"] {
    draft.bundle = invalid
    #expect(draft.word == nil)
  }
  draft.bundle = "com.example.editor"
  #expect(draft.word?.bundle == "com.example.editor")
}

@Test func changingTheSpellingOrTargetInTheEditorRequiresFreshSharingConsent() throws {
  let word = try VoiceWord(bundle: "mail", spelling: "HyprVoice", variants: ["Hyper"], cloud: true)
  var draft = WordDraft(editing: word)
  #expect(draft.original == word)
  #expect(draft.word == word)
  draft.spelling = "Private"
  #expect(draft.word?.cloud == false)
  draft.cloud = true
  draft.bundle = "chat"
  #expect(draft.word?.cloud == false)
  draft.cloud = true
  draft.allApps = true
  #expect(draft.word?.cloud == false)
  #expect(draft.original == word)
}

@Test @MainActor func aPersonalCopyKeepsTheLuaSpellingAndVariantsButNeverItsConsent() throws {
  let file = temporaryDictionary()
  defer { try? FileManager.default.removeItem(at: file.deletingLastPathComponent()) }
  let setup = VoiceSetup(dictionaryFile: file)
  setup.settings = try config(#"word("mail", "HyprVoice", {"Hyper Voice"}, {cloud=true})"#)
  let lua = try #require(setup.settings.words.first)
  let draft = WordDraft(editing: lua, fromLua: true)
  let copy = try #require(draft.word)
  #expect(draft.original == nil)
  #expect(copy.bundle == "mail" && copy.spelling == "HyprVoice")
  #expect(copy.variants == ["Hyper Voice"])
  #expect(!copy.cloud)
  try setup.dictionary.save(copy, replacing: draft.original)
  #expect(setup.effective.profile(for: "mail").cloudWords.isEmpty)
  #expect(setup.settings.words == [lua])
}

@Test func theDictionarySearchFindsSpellingsVariantsAndBundleIDs() throws {
  let voice = try VoiceWord(bundle: "*", spelling: "HyprVoice", variants: ["Hyper Voice"])
  let code = try VoiceWord(bundle: "com.example.editor", spelling: "CodeKit")
  let entries = [voice, code]
  #expect(entries.matchingWords("   ") == [code, voice])
  #expect(entries.matchingWords("  hypr  ") == [voice])
  #expect(entries.matchingWords("Hyper v") == [voice])
  #expect(entries.matchingWords("EDITOR") == [code])
  #expect(entries.matchingWords("whisper").isEmpty)
}

@Test @MainActor func theDictionaryHasADedicatedSettingsPageAndRetainsEntriesAfterReset() throws {
  let file = temporaryDictionary()
  defer { try? FileManager.default.removeItem(at: file.deletingLastPathComponent()) }
  let setup = VoiceSetup(dictionaryFile: file)
  setup.page = try #require(VoicePage(rawValue: "dictionary"))
  let word = try VoiceWord(bundle: "*", spelling: "HyprVoice")
  try setup.dictionary.save(word)
  setup.resetOverrides()
  #expect(setup.page.rawValue == "dictionary")
  #expect(setup.dictionary.words == [word])
}

@Test @MainActor func outsideClientsCannotInterruptALocalDictionaryEdit() throws {
  let setup = VoiceSetup(dictionaryFile: temporaryDictionary())
  setup.wordEditor = WordDraft()
  let args = ["voice.word.set", "*", "Shared", "[]", "cloud"]
  #expect(throws: CommandError.self) { try setup.offer(args) }
  #expect(setup.proposal == nil)
  setup.wordEditor = nil
  try setup.offer(args)
  #expect(setup.proposal != nil)
}

@Test @MainActor func onlyTheSameSpellingInTheSameScopeCountsAsAnExistingPersonalCopy() throws {
  let file = temporaryDictionary()
  defer { try? FileManager.default.removeItem(at: file.deletingLastPathComponent()) }
  let setup = VoiceSetup(dictionaryFile: file)
  let privateCopy = try VoiceWord(bundle: "*", spelling: "HyprVoice", variants: ["Other"])
  try setup.dictionary.save(privateCopy)
  let lua = try VoiceWord(bundle: "*", spelling: "hyprvoice", cloud: true)
  let app = try VoiceWord(bundle: "mail", spelling: "HyprVoice")
  let alias = try VoiceWord(bundle: "*", spelling: "Other")
  #expect(setup.dictionary.entry(for: lua) == privateCopy)
  #expect(setup.dictionary.entry(for: app) == nil)
  #expect(setup.dictionary.entry(for: alias) == nil)
}

@Test func editorKeepsFavoritesIndependentOfCloudSharing() throws {
  let word = try VoiceWord(bundle: "*", spelling: "Local", cloud: true, favorite: true)
  let copy = WordDraft(editing: word, fromLua: true)
  #expect(copy.word?.favorite == true)
  #expect(copy.word?.cloud == false)
  #expect(WordDraft(editing: word).word == word)
}
