import HyprIPC

package enum AppLanguage: String, Codable, Sendable {
  case de, en, fr, es, it

  package init(_ code: String) throws {
    guard let language = Self(rawValue: code) else {
      throw CommandError("Invalid language (expected de, en, fr, es or it)")
    }
    self = language
  }
}
