/// The services with a voice that need a key. Each one has its own.
package enum VoiceService: String, CaseIterable, Sendable {
  case cloud, gemini
  case elevenLabs = "elevenlabs"

  /// Who runs the service, in front of every reason that it gives.
  package var provider: String { self == .elevenLabs ? "ElevenLabs" : "Google" }
}
