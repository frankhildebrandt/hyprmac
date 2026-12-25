import Foundation
import Testing

@testable import HyprAvatarApp

/// Sound stumbles over digits, but it reads words well.
@Test(arguments: [
  ("Es kamen 1500 Gäste.", "Es kamen eintausendfünfhundert Gäste."),
  ("Plus 1.500 Euro und 12,5 %.", "Plus eintausendfünfhundert Euro und zwölf Komma fünf %."),
  ("Um 15:30 Uhr sind es 3.", "Um fünfzehn:dreißig Uhr sind es drei."),
  ("Am 24.12.2026 ist Schluss.", "Am 24. Dezember zweitausendsechsundzwanzig ist Schluss."),
  ("Der 3. Versuch", "Der 3. Versuch"),
  ("Version 3.2.1 für H2 und Agent 007", "Version 3.2.1 für H2 und Agent 007"),
])
func numbersBecomeWords(_ written: String, _ spoken: String) {
  #expect(SpokenNumbers(language: "de-DE").words(for: written) == spoken)
}

@Test func everyLanguageHasItsOwnWordsAndSeparators() {
  let english = SpokenNumbers(language: "en-GB")
  #expect(english.words(for: "1,500 and 2.5") == "one thousand five hundred and two point five")
}
