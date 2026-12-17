import Foundation

package struct CommandError: LocalizedError {
  package let message: String
  package let unavailable: Bool
  package init(_ message: String, unavailable: Bool = false) {
    self.message = message
    self.unavailable = unavailable
  }
  package var errorDescription: String? { message }
}
