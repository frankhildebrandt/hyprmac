import Foundation

/// A hold owns one recording. Only its final result can leave the overlay.
package struct Dictation {
  package enum Phase: String { case idle, listening, transcribing }
  package private(set) var phase = Phase.idle
  package private(set) var preview = ""
  package private(set) var id: UUID?

  package init() {}

  package mutating func begin() -> UUID? {
    guard phase == .idle else { return nil }
    phase = .listening
    id = UUID()
    return id
  }

  package mutating func update(_ text: String, for id: UUID) {
    guard self.id == id else { return }
    preview = text
  }

  package mutating func release() -> UUID? {
    guard phase == .listening else { return nil }
    phase = .transcribing
    return id
  }

  package mutating func cancel() { self = Dictation() }

  /// Nothing remains after silence. Control characters never reach the target app, so they end in an error.
  package mutating func complete(_ text: String, for id: UUID) throws -> String? {
    guard self.id == id, phase == .transcribing else { return nil }
    cancel()
    let result = text.trimmingCharacters(in: .whitespacesAndNewlines)
      .replacingOccurrences(of: "\r\n", with: "\n")
      .replacingOccurrences(of: "\r", with: "\n")
      .replacingOccurrences(of: "\t", with: " ")
    guard !result.utf8.contains(where: { ($0 < 32 && $0 != 10) || $0 == 127 })
    else { throw VoiceFailure.recognizer }
    return result.isEmpty ? nil : result
  }
}
