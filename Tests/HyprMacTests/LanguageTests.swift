import Testing

@testable import HyprMacKit

@Test func onlySupportedLanguageCodesReplaceTheSystemLanguage() throws {
  #expect(try Settings.load("").language == nil)
  for code in ["de", "en", "es", "it", "fr"] {
    #expect(try Settings.load("option('language','\(code)')").language?.rawValue == code)
  }
  for invalid in ["'FR'", "'pt'", "''", "false", "1", "'en-US'"] {
    #expect(throws: CommandError.self) { try Settings.load("option('language',\(invalid))") }
  }
}
