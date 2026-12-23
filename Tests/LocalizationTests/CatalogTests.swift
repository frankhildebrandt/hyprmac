import Foundation
import Testing

@Test(arguments: ["App", "Avatar", "Browser", "Voice"])
func everyLanguageShipsTheSameMessagesAndArguments(_ app: String) throws {
  try withCatalog(app) { bundle in
    func strings(_ language: String) throws -> [String: String] {
      let file = bundle.bundleURL.appending(path: language + ".lproj/Localizable.strings")
      return try PropertyListDecoder().decode([String: String].self, from: Data(contentsOf: file))
    }
    let english = try strings("en")
    #expect(!english.isEmpty)
    for (key, value) in english { #expect(key == value) }
    for language in ["de", "fr", "es", "it"] {
      let translated = try strings(language)
      #expect(translated.keys == english.keys)
      for (key, value) in translated {
        #expect(!value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        #expect(key.matches(of: /%./).map(\.output) == value.matches(of: /%./).map(\.output))
      }
    }
  }
}
