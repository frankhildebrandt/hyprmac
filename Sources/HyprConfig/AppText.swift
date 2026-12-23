import Foundation

package struct AppText: Sendable {
  private let bundle: Bundle
  private let language: AppLanguage?

  package init(_ language: AppLanguage? = nil, bundle: Bundle = .main) {
    self.language = language
    self.bundle = bundle
  }

  /// For the names of languages and their order.
  package var locale: Locale {
    language.map { Locale(identifier: $0.rawValue) } ?? .autoupdatingCurrent
  }

  package func callAsFunction(_ english: String) -> String {
    if let language {
      return bundle.localizedString(
        forKey: english, value: english, table: nil,
        localizations: [Locale.Language(identifier: language.rawValue)])
    }
    return bundle.localizedString(forKey: english, value: english, table: nil)
  }

  package func callAsFunction(_ english: String, _ argument: String) -> String {
    String(format: self(english), argument)
  }
}
