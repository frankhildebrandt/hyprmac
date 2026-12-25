import Foundation
import HyprIPC

/// The words that start a dictation, with the sounds the keyword model may hear for them.
package struct ActivationPhrase: Sendable, Equatable {
  package let text: String
  package let sounds: [String]

  package static let standard = try! ActivationPhrase("Hey Computer")

  /// A single or very short word would start dictations in normal conversations.
  package init(_ value: String) throws {
    let words = value.split(whereSeparator: \.isWhitespace)
    guard (2...4).contains(words.count), words.reduce(0, { $0 + $1.count }) >= 6,
      let sounds = PhraseSounds.variants(of: words.map { $0.lowercased() })
    else {
      throw CommandError("Use two to four words with at least six letters from A to Z")
    }
    text = words.joined(separator: " ")
    self.sounds = sounds
  }
}
