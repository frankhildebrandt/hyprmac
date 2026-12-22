import HyprVoice
import Observation
import Testing

@MainActor @Observable private final class PlayerProbe {
  var commands: [UInt32] = []
  var reads = 0

  func transport(afterPause: MediaTransport.Player) -> MediaTransport {
    MediaTransport(
      read: {
        self.reads += 1
        return self.reads == 1 ? (7, 1) : afterPause
      },
      send: {
        self.commands.append($0)
        return true
      })
  }
}

@Test(.timeLimit(.minutes(1))) @MainActor
func onlyAcceptedRecordingsPausePlayersAndRestoreOnceEvenWhenLuaChanges() async throws {
  let voice = runtime()
  voice.settings = try config("app('private.app', {playback='pause'})")
  voice.playback.output = {
    Issue.record("Pause never changes device volume")
    return nil
  }
  let probe = PlayerProbe()
  voice.playback.transport = probe.transport(afterPause: (7, 2))
  try voice.execute(.start, remote: true)
  #expect(probe.commands.isEmpty)
  try voice.execute(.start)
  try await waitForVoice { probe.commands == [1] }
  voice.settings = VoiceSettings()
  try voice.execute(.stop)
  try voice.execute(.cancel)
  try await waitForVoice { probe.commands == [1, 0] }
  voice.capture = { _ in throw VoiceFailure.microphone }
  voice.settings = try config("option('playback', 'pause')")
  #expect(throws: VoiceFailure.microphone) { try voice.execute(.start) }
  #expect(probe.commands == [1, 0])
}

@Test(.timeLimit(.minutes(1))) @MainActor
func macTransportOnlyResumesTheSamePausedPlayer() async throws {
  for (id, state, resume): (Int32, UInt32, Bool) in [
    (7, 2, true), (8, 2, false), (7, 1, false), (7, 0, false),
  ] {
    let voice = runtime()
    voice.settings = try config("option('playback', 'pause')")
    let probe = PlayerProbe()
    voice.playback.transport = probe.transport(afterPause: (id, state))
    voice.playback.output = {
      Issue.record("Known player should not affect the volume")
      return nil
    }
    try voice.execute(.start)
    try await waitForVoice { probe.commands == [1] }
    try voice.execute(.stop)
    try await waitForVoice { probe.reads == 2 }
    #expect(probe.commands == (resume ? [1, 0] : [1]))
    try voice.execute(.cancel)
  }
}

@Test(.timeLimit(.minutes(1))) @MainActor
func releasingDuringStatusLookupNeverSendsALatePauseOrLowersTheVolume() async throws {
  let voice = runtime()
  let probe = PlayerProbe()
  let speaker = PlaybackSpeaker()
  voice.settings = try config("option('playback','pause')")
  voice.playback.output = { speaker }
  let (replies, reply) = AsyncStream<Int>.makeStream()
  voice.playback.transport = MediaTransport(
    read: {
      probe.reads += 1
      var iterator = replies.makeAsyncIterator()
      _ = await iterator.next()
      probe.reads += 1
      return (7, 1)
    },
    send: {
      probe.commands.append($0)
      return true
    })
  try voice.execute(.start)
  try await waitForVoice { probe.reads == 1 }
  try voice.execute(.stop)
  reply.finish()
  try await waitForVoice { probe.reads == 2 }
  #expect(probe.commands.isEmpty)
  #expect(speaker.writes.isEmpty)
}
