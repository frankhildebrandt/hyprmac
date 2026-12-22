import Foundation
import HyprConfig
import HyprVoice
import Testing

@Test(.timeLimit(.minutes(1))) @MainActor
func liveContextRequiresItsOwnPermissionAndIsSentOnlyOnceAfterConnection() async throws {
  for mode in ["cloud", "local", "off"] {
    let peer = livePeer()
    let voice = try liveRuntime(peer)
    voice.settings = try config(
      """
      app("private.app", {model = "openai-live", context = "\(mode)"})
      word("*", "HyprVoice", {}, {cloud = true})
      """)
    let field = contextField(voice, "Davor steht\nSwiftUI")
    field.onRead = { #expect(peer.connections.count == 1) }
    voice.insert = { _, words in
      #expect(words == "hyper voice")
      return true
    }
    try voice.hold(.start)
    try voice.hold(.stop)
    try await waitForVoice { voice.state.dictation.phase == .idle }
    #expect(field.queries.count == (mode == "cloud" ? 1 : 0))
    let session = try #require(peer.messages.first?["session"] as? [String: Any])
    let audio = try #require(session["audio"] as? [String: Any])
    let input = try #require(audio["input"] as? [String: Any])
    let settings = try #require(input["transcription"] as? [String: Any])
    #expect(settings["keywords"] as? [String] == ["HyprVoice"])
    #expect(settings["prompt"] as? String == (mode == "cloud" ? "Davor steht SwiftUI" : nil))
    #expect(!String(describing: peer.messages.dropFirst()).contains("SwiftUI"))
  }
}
