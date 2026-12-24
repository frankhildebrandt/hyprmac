import HyprIPC

package enum AppLanguage: String, CaseIterable, Codable, Sendable {
  case de, en, es, fr, it

  package init(_ code: String) throws {
    guard let language = Self(rawValue: code) else {
      throw CommandError("Invalid language (expected de, en, fr, es or it)")
    }
    self = language
  }
}
