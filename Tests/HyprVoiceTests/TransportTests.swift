import HyprVoice
import Observation
import Synchronization
import Testing

@Test(.timeLimit(.minutes(1))) @MainActor
func ambiguousStatusCannotSendATransportCommand() async throws {
  for state in [0, 1, 2, 3] {
    let source = Mutex<Int32>(7)
    let voice = runtime()
    let lowered = LoweredSpeaker()
    voice.settings = try config("option('playback','pause')")
    voice.playback.output = { lowered }
    voice.playback.transport = MediaTransport(
      pid: { reply in
        let pid = source.withLock { value in
          defer { value += 1 }
          return value
        }
        reply(pid)
      },
      state: { reply in reply(UInt32(state)) },
      send: { _ in
        Issue.record("The player changed during lookup")
        return false
      })
    try voice.execute(.start)
    try await waitForVoice { lowered.volume == 0.3 }
    try voice.execute(.cancel)
    #expect(lowered.volume == 0.75)
  }
}

@MainActor @Observable private final class LoweredSpeaker: PlaybackOutput {
  var volume: Float? = 0.75
  func setVolume(_ value: Float) -> Bool {
    volume = value
    return true
  }
}

@Test(.timeLimit(.minutes(1))) @MainActor
func missingTransportReplyFallsBackWithoutHoldingTheUI() async throws {
  let voice = runtime()
  let speaker = LoweredSpeaker()
  voice.settings = try config("option('playback','pause')")
  voice.playback.output = { speaker }
  voice.playback.transport = MediaTransport(
    pid: { $0(7) }, state: { _ in },
    timeout: .milliseconds(5),
    send: { _ in
      Issue.record("Status was never delivered")
      return false
    })
  try voice.execute(.start)
  try await waitForVoice { speaker.volume == 0.3 }
  try voice.execute(.cancel)
  #expect(speaker.volume == 0.75)
}

@Test @MainActor func theMacAdapterDoesNotRequireMediaRemoteToBeInstalled() throws {
  let voice = runtime()
  let speaker = LoweredSpeaker()
  voice.settings = try config("option('playback','pause')")
  voice.playback.output = { speaker }
  voice.playback.transport = MediaTransport(macSymbol: { _ in nil })
  try voice.execute(.start)
  #expect(speaker.volume == 0.3)
  try voice.execute(.stop)
  #expect(speaker.volume == 0.75)
}
