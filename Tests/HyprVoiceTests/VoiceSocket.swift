import Foundation
import HyprIPC
import HyprVoice

/// The local server of one runtime in its own directory, together with a client for it.
@MainActor final class VoiceSocket {
  let directory: URL
  private let session = UUID()
  private let server: LocalServer

  init(_ voice: VoiceRuntime) throws {
    directory = Endpoint.voice.directory(session: session)
    server = try voice.listen(session: session)
  }

  func request(_ method: String, _ params: Message = [:]) async throws -> String {
    let line = try Wire.encode(["jsonrpc": "2.0", "id": 9, "method": method, "params": params])
    return try await Endpoint.voice.exchange(line, session: session)
  }

  func close() {
    server.stop()
    try? FileManager.default.removeItem(at: directory)
  }
}
