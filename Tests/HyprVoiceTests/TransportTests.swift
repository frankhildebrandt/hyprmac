import HyprVoice
import Synchronization
import Testing

@Test(.timeLimit(.minutes(1)), arguments: [UInt32(1), 2]) @MainActor
func aPlayerThatChangesDuringTheLookupGetsNoCommand(state: UInt32) async throws {
  let source = Mutex<Int32>(7)
  try await expectLowerVolume(
    pid: { reply in
      let pid = source.withLock { value in
        defer { value += 1 }
        return value
      }
      reply(pid)
    }, state: state)
}

@Test(.timeLimit(.minutes(1)), arguments: [UInt32(0), 3]) @MainActor
func anUnclearPlayerStatusLowersTheVolumeInstead(state: UInt32) async throws {
  try await expectLowerVolume(pid: { $0(7) }, state: state)
}

@MainActor private func expectLowerVolume(
  pid: @escaping MediaTransport.Query<Int32>, state: UInt32
) async throws {
  let voice = runtime()
  let speaker = PlaybackSpeaker()
  voice.settings = try config("option('playback','pause')")
  voice.playback.output = { speaker }
  voice.playback.transport = MediaTransport(
    pid: pid, state: { $0(state) },
    send: { _ in
      Issue.record("Unexpected transport command")
      return false
    })
  try voice.execute(.start)
  try await waitForVoice { speaker.volume == 0.2 }
  try voice.execute(.cancel)
  #expect(speaker.volume == 0.5)
}

@Test(.timeLimit(.minutes(1))) @MainActor
func missingTransportReplyFallsBackWithoutHoldingTheUI() async throws {
  let voice = runtime()
  let speaker = PlaybackSpeaker()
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
  try await waitForVoice { speaker.volume == 0.2 }
  try voice.execute(.cancel)
  #expect(speaker.volume == 0.5)
}

@Test @MainActor func theMacAdapterDoesNotRequireMediaRemoteToBeInstalled() throws {
  let voice = runtime()
  let speaker = PlaybackSpeaker()
  voice.settings = try config("option('playback','pause')")
  voice.playback.output = { speaker }
  voice.playback.transport = MediaTransport(macSymbol: { _ in nil })
  try voice.execute(.start)
  #expect(speaker.volume == 0.2)
  try voice.execute(.stop)
  #expect(speaker.volume == 0.5)
}
