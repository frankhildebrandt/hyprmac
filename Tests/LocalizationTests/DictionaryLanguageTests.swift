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

/// These texts reach the catalog through a variable, so the search for literals misses them.
@Test func theDictionarySectionsAreTranslated() throws {
  try withCatalog("Voice") { bundle in
    for language in [AppLanguage.de, .fr, .es, .it] {
      let text = AppText(language, bundle: bundle)
      for key in [
        "Personal entries", "Lua entries (read-only)", "Personal copy", "Edit copy",
        "Check ~/.hyprvoice/dictionary.json. Editing and cloud hints are paused.",
        "Check the Lua file. Cloud hints are paused.",
      ] {
        #expect(text(key) != key)
      }
    }
  }
}
