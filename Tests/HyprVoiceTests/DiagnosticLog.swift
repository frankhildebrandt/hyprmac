import Foundation
import HyprVoice
import Testing

/// Read the same private file a user would inspect, without touching their home directory.
@MainActor final class DiagnosticLog {
  let directory = temporaryDictionary().deletingLastPathComponent()
  let voice = runtime()
  var file: URL { directory.appending(path: "diagnostics.json") }

  init() throws {
    try FileManager.default.createDirectory(
      at: directory, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
    voice.diagnostics = VoiceDiagnostics(directory: directory)
  }

  func close() {
    voice.diagnostics?.flush()
    try? FileManager.default.removeItem(at: directory)
  }

  func entries() throws -> [[String: Any]] {
    voice.diagnostics?.flush()
    let data = try Data(contentsOf: file)
    return try #require(JSONSerialization.jsonObject(with: data) as? [[String: Any]])
  }

  func one() throws -> [String: Any] {
    let records = try entries()
    try #require(records.count == 1)
    return records[0]
  }

  func finish() async throws {
    try voice.hold(.stop)
    try await waitForVoice { self.voice.state.dictation.phase == .idle }
  }
}
