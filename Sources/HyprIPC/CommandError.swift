import Foundation

package struct CommandError: LocalizedError {
  package let message: String
  /// The message without the text that somebody gave. A configuration can hold keys, but everybody can read its error.
  package let reason: String
  package let unavailable: Bool
  package init(_ message: String, reason: String? = nil, unavailable: Bool = false) {
    self.message = message
    self.reason = reason ?? message
    self.unavailable = unavailable
  }
  package var errorDescription: String? { message }
}
