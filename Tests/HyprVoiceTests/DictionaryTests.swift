import HyprIPC
import HyprVoice
import Testing

@Test func oneSpellingCoversMultipleWholeWordVariants() throws {
  let settings = try config(
    #"word("*", "HyprVoice", {"Hyper Voice", "Hyper-Voice", "HyperVoice"})"#)
  let profile = settings.profile(for: "com.example.chat")
  #expect(
    profile.format("Hyper voice, HYPER-VOICE, hypervoice. SuperHyperVoice, Hyper Voices.")
      == "HyprVoice, HyprVoice, HyprVoice. SuperHyperVoice, Hyper Voices.")
}

@Test func aWordAloneRestoresCaseAcrossModelsWithoutChangingSubstrings() throws {
  let prefs = try config(#"word("*", "HyprVoice")"#)
  for model in VoiceModel.allCases {
    var profile = prefs.profile(for: "any")
    profile.model = model
    #expect(
      profile.format("HYPRVOICE, hyprvoice2, _hyprvoice") == "HyprVoice, hyprvoice2, _hyprvoice")
  }
}

@Test func onlyExplicitlySharedTargetSpellingsBelongToTheSelectedCloudDictionary() throws {
  let prefs = try config(
    """
    word("*", "HyprVoice", {"Hyper Voice", "Hyper-Voice"}, {cloud=true})
    word("*", "PrivateName")
    word("mail", "PrivateMail", {}, {cloud=false})
    word("mail", "PublicMail", {"Public Mail"}, {cloud=true})
    word("other", "OtherName", {}, {cloud=true})
    replace("mail", "Old Name", "LegacyName")
    """)
  let profile = prefs.profile(for: "mail")
  #expect(profile.dictionaryWords == ["PrivateMail", "PublicMail", "HyprVoice", "PrivateName"])
  #expect(profile.cloudWords == ["PublicMail", "HyprVoice"])
}

@Test func luaWordRequiresAnExplicitBooleanAndAnActualListOfStrings() {
  for arguments in [
    "1, 'Name'", "'*', 12", "'*', 'Name', false", "'*', 'Name', {42}",
    "'*', 'Name', {cloud=true}", "'*', 'Name', {[2]='name'}",
    "'*', 'Name', {}, true", "'*', 'Name', {}, {cloud='true'}",
    "'*', 'Name', {}, {cloud=1}", "'*', 'Name', {}, {share=true}",
    "'*', 'Name', {}, {cloud=true}, 'extra'",
  ] {
    #expect(throws: CommandError.self) { try config("word(\(arguments))") }
  }
}

@Test func malformedWordScopesAndPhrasesRejectTheWholeConfiguration() {
  let longPhrase = String(repeating: "A", count: 129)
  for arguments in [
    "'', 'Name'", "'com.*', 'Name'", "'work chat', 'Name'", "'*', ''",
    "'*', ' '", "'*', 'Name', {'  '}", "'*', 'Name', {'\\n'}", "'*', 'Name\\r'",
    "'*', 'Name', {'word\\t'}", "'*', '\(longPhrase)'", "'*', 'Name', {'\(longPhrase)'}",
  ] {
    #expect(throws: CommandError.self) {
      _ = try config("word('*', 'Other') word(\(arguments))")
    }
  }
}

@Test func anAppWordShadowsTheGlobalEntryIncludingItsCloudPermission() throws {
  let prefs = try config(
    """
    word("*", "HyprVoice", {"Global Voice"}, {cloud=true})
    word("mail", "HYPRVOICE", {"Mail Voice"})
    """)
  let mail = prefs.profile(for: "mail")
  #expect(
    mail.format("Global Voice, Mail Voice, hyprvoice") == "Global Voice, HYPRVOICE, HYPRVOICE")
  #expect(mail.dictionaryWords == ["HYPRVOICE"])
  #expect(mail.cloudWords.isEmpty)
  #expect(prefs.profile(for: "mail.other").cloudWords == ["HyprVoice"])
}

@Test func appVariantsAndReplacementsBeatGlobalVariantsWithoutSharingShadowedWords() throws {
  let prefs = try config(
    """
    word("*", "Global", {"spoken", "second", "third"}, {cloud=true})
    word("mail", "Private", {"Spoken"})
    replace("mail", "second", "Secret")
    """)
  let mail = prefs.profile(for: "mail")
  #expect(mail.format("spoken second third") == "Private Secret Global")
  #expect(mail.cloudWords.isEmpty)
  #expect(prefs.profile(for: "any").cloudWords == ["Global"])
}

@Test func conflictingDictionaryEntriesInOneScopeAreRejectedRegardlessOfCase() {
  for duplicate in [
    "word('mail', 'STRASSE')", "word('mail', 'Other', {'street'})", "word('mail', 'Street')",
  ] {
    #expect(throws: CommandError.self) {
      _ = try config("word('mail', 'Straße', {'Street'}, {cloud=true}) " + duplicate)
    }
  }
}

@Test func wordsAndReplacementsShareOneLiteralLongestMatchAtWholeWordBoundaries() throws {
  let profile = try config(
    """
    word("*", "VS Code", {"Visual Studio Code"})
    word("*", "Kaffee", {"cafe"})
    replace("editor", "Visual", "Grafik")
    replace("editor", "Code", "Quelltext")
    """
  ).profile(for: "editor")
  #expect(
    profile.format("Visual Studio Code, Code, cafe, cafe\u{301}")
      == "VS Code, Quelltext, Kaffee, café")
}

@Test func equivalentUnicodeVariantsMatchAcrossFileAndSpeechNormalization() throws {
  for (variant, spoken) in [("Cafe\u{301}", "Café"), ("Café", "Cafe\u{301}")] {
    let source = #"word("*", "Kaffee", {"\#(variant)"})"#
    let profile = try config(source).profile(for: "editor")
    #expect(profile.format("Im \(spoken) mit Cafés.") == "Im Kaffee mit Cafés.")
  }
}
