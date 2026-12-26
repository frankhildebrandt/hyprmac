import Foundation
import HyprDictation

/// Only HyprVoice writes the history. A failed log write must never change a dictation.
package final class VoiceDiagnostics: Sendable {
  private let storage: VoiceRulesFile
  private let queue = DispatchQueue(label: "HyprVoice.diagnostics", qos: .utility)

  package init(directory: URL) {
    storage = VoiceRulesFile(file: directory.appending(path: "diagnostics.json"))
  }

  func record(_ entry: VoiceReport) {
    queue.async { [self] in try? append(entry) }
  }

  package func flush() { queue.sync {} }

  private func append(_ entry: VoiceReport) throws {
    try storage.checkDirectory()
    var entries = [VoiceReport]()
    if let data = try storage.data() {
      let decoder = JSONDecoder()
      decoder.dateDecodingStrategy = .iso8601
      entries = (try? decoder.decode([VoiceReport].self, from: data)) ?? []
    }
    entries.append(entry)
    let encoder = JSONEncoder()
    encoder.dateEncodingStrategy = .iso8601
    encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
    try storage.write(entries.suffix(100), using: encoder)
  }
}

struct VoiceReport: Codable, Sendable {
  enum Access: String, Codable { case local, hyprMac }
  enum Stage: String, Codable { case capture, recording, processing, insertion }
  enum Outcome: String, Codable { case delivered, copyOffered, empty, failed, cancelled }

  let startedAt: Date
  let access: Access
  let stage: Stage
  let outcome: Outcome
  let failure: VoiceFailure?
  let field: FieldReport
  let durationMs: Int
  let processingMs: Int?
  let insertionMs: Int?
}
