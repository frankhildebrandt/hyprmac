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

@Test(arguments: [
  ("App", "HyprMacKit"), ("Avatar", "HyprAvatarApp"), ("Browser", "HyprBrowserApp"),
  ("Voice", "HyprVoice"),
])
func everyTextInTheCodeIsInTheCatalog(_ app: String, _ module: String) throws {
  let files = try FileManager.default.subpathsOfDirectory(
    atPath: root.appending(path: "Sources/" + module).path
  ).filter { $0.hasSuffix(".swift") }
  let texts = try files.flatMap { file in
    try String(contentsOf: root.appending(path: "Sources/\(module)/\(file)"), encoding: .utf8)
      .matches(of: /text\(\s*"([^"\\]+)"/).map { String($0.1) }
  }
  #expect(texts.count > 25)
  try withCatalog(app) { bundle in
    let file = bundle.bundleURL.appending(path: "en.lproj/Localizable.strings")
    let catalog = try PropertyListDecoder().decode(
      [String: String].self, from: Data(contentsOf: file))
    #expect(Set(texts).subtracting(catalog.keys) == [])
  }
}
