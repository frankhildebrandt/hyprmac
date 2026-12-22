import HyprConfig
import Testing

@Test func cloudContextExplainsThatEvenLocalDictionaryWordsCanAppearInTheExcerpt() throws {
  try withCatalog("Voice") { bundle in
    let notice =
      "Your speech provider can receive up to 500 characters before the cursor, including words marked local only in your dictionary. In a browser, this applies to all sites."
    for (language, dictionary, browser) in [
      (AppLanguage.en, "local only in your dictionary", "all sites"),
      (.de, "im Wörterbuch nur lokal", "alle Websites"),
      (.fr, "usage local dans votre dictionnaire", "tous les sites"),
      (.es, "uso local del diccionario", "todos los sitios"),
      (.it, "dizionario riservate all’uso locale", "tutti i siti"),
    ] {
      let warning = AppText(language, bundle: bundle)(notice)
      #expect(warning.contains("500"))
      #expect(warning.contains(dictionary))
      #expect(warning.contains(browser))
    }
  }
}

@Test func invalidContextFilesExplainWhereToRestoreThePausedFeature() throws {
  try withCatalog("Voice") { bundle in
    for (language, paused) in [
      (AppLanguage.en, "is off"), (.de, "ist aus"), (.fr, "désactivé"),
      (.es, "desactivado"), (.it, "disattivato"),
    ] {
      let text = AppText(language, bundle: bundle)
      let notice = text("Field context is off. Check ~/.hyprvoice/field-context.json.")
      #expect(notice.contains(paused))
      #expect(notice.contains("~/.hyprvoice/field-context.json"))
    }
  }
}
