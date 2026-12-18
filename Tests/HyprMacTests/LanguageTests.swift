import Foundation
import Testing

@testable import HyprMacKit

@Test func languageChangesOnlyWithAValidConfiguration() throws {
  let file = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
  defer { try? FileManager.default.removeItem(at: file) }
  var settings = Settings()
  for code in ["de", "en", "es", "it", "fr"] {
    try "option('language','\(code)')".write(to: file, atomically: true, encoding: .utf8)
    try settings.reload(file)
    #expect(settings.language?.rawValue == code)
  }
  for invalid in ["'FR'", "'pt'", "''", "false", "1", "'en-US'"] {
    try "option('language',\(invalid))".write(to: file, atomically: true, encoding: .utf8)
    #expect(throws: CommandError.self) { try settings.reload(file) }
    #expect(settings.language == .fr)
  }
  try "".write(to: file, atomically: true, encoding: .utf8)
  try settings.reload(file)
  #expect(settings.language == nil)
}
