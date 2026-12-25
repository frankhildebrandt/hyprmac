import Foundation

/// What macOS recognizes in a recording.
struct TakeTools: Sendable {
  /// Finds the words in a sound file in this language. Without a speech model there are none.
  typealias Listener = @Sendable (URL, String) async throws -> [HeardWord]

  static let macOS = TakeTools(mask: ForegroundMask.find, hear: WordListener.words)

  let mask: PersonMask
  let hear: Listener
}
