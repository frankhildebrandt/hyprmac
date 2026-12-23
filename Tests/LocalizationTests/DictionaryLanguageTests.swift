import HyprConfig
import Testing

@Test func everyDictionaryConsentExplainsThatUnspokenSpellingsCanBeSent() throws {
  try withCatalog("Voice") { bundle in
    let notice =
      "Your selected cloud speech provider receives this spelling even if you don’t say it. Variants stay on your Mac."
    for (language, unspoken) in [
      (AppLanguage.en, "even if you don’t say it"), (.de, "auch wenn du sie nicht aussprichst"),
      (.fr, "même si vous ne la prononcez pas"), (.es, "aunque no la pronuncies"),
      (.it, "anche se non la pronunci"),
    ] {
      let text = AppText(language, bundle: bundle)
      #expect(text(notice).contains(unspoken))
      #expect(text(notice).contains("Mac"))
    }
  }
}

@Test func personalDictionaryActionsAndFailureMessagesAreLocalized() throws {
  try withCatalog("Voice") { bundle in
    for language in [AppLanguage.de, .fr, .es, .it] {
      let text = AppText(language, bundle: bundle)
      for key in [
        "Reset word counts",
        "Clear Groq word counts for all apps? Favorites and sharing stay unchanged.",
        "Couldn’t reset word counts.",
        "To rank Groq hints, HyprVoice counts shared words locally per app after insertion with any model.",
        "Favorite for Groq", "Add word", "Edit word", "Remove word", "Local only", "Cloud sharing",
        "No matching personal entry.", "Couldn’t save. Check the file and conflicting entries.",
        "Changing this entry can restore earlier sharing rules.",
        "Share this spelling with cloud speech recognition",
      ] {
        #expect(text(key) != key)
      }
    }
  }
}

@Test func theDictionaryEditorAndItsPersistenceNoticeAreTranslated() throws {
  try withCatalog("Voice") { bundle in
    for language in [AppLanguage.de, .fr, .es, .it] {
      let text = AppText(language, bundle: bundle)
      for key in [
        "Dictionary", "Personal entries", "Lua entries (read-only)", "Personal copy",
        "Overridden", "Edit copy",
        "Find a spelling, variant or app", "No words found", "One app", "App bundle ID",
        "Preferred spelling", "Variants (one per line)", "Save",
        "Personal entries are saved, even when you return to Lua.",
        "Check ~/.hyprvoice/dictionary.json. Editing and cloud hints are paused.",
        "Check the Lua file. Cloud hints are paused.",
      ] {
        #expect(text(key) != key)
      }
    }
  }
}
