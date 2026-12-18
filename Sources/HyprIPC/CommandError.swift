import Foundation

package struct CommandError: LocalizedError {
  package let message: String
  package init(_ message: String) { self.message = message }
  package var errorDescription: String? { message }
}
