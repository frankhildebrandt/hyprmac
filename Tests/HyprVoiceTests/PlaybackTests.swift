import Foundation
import HyprVoice
import Observation
import Testing

@MainActor @Observable final class PlaybackSpeaker: PlaybackOutput {
  var volume: Float? = 0.5
  var writes = [Float]()
  var rounded = false
  var manualChange: Float?

  func setVolume(_ value: Float) -> Bool {
    writes.append(value)
    volume = manualChange ?? (rounded ? (value * 16).rounded() / 16 : value)
    return true
  }
}

@Test @MainActor func aSimultaneousVolumeIncreaseIsNeverTreatedAsHardwareRounding() throws {
  let voice = runtime()
  let speaker = PlaybackSpeaker()
  voice.playback.output = { speaker }
  speaker.manualChange = 0.9
  try voice.execute(.start)
  speaker.manualChange = nil
  try voice.execute(.cancel)
  #expect(speaker.writes == [0.2])
  #expect(speaker.volume == 0.9)
}

@Test @MainActor func cancellationRestoresTheRoundedVolumeOnTheOriginalDeviceOnly() throws {
  let voice = runtime()
  let speaker = PlaybackSpeaker()
  speaker.rounded = true
  let headset = PlaybackSpeaker()
  voice.playback.output = { speaker }
  try voice.execute(.start)
  #expect(speaker.volume == 0.1875)
  voice.playback.output = { headset }
  try voice.execute(.cancel)
  #expect(speaker.volume == 0.5)
  #expect(headset.writes.isEmpty)
}

@Test(.timeLimit(.minutes(1))) @MainActor
func releaseRestoresTheOriginalVolumeBeforeTranscriptionFinishes() async throws {
  let voice = runtime()
  let device = PlaybackSpeaker()
  voice.playback.output = { device }
  voice.insert = { _, _ in true }
  try voice.hold(.start)
  #expect(device.writes == [0.2])
  try voice.hold(.stop)
  #expect(voice.state.dictation.phase == .transcribing)
  #expect(device.writes == [0.2, 0.5])
  try await waitForVoice { voice.state.dictation.phase == .idle }
  #expect(device.writes == [0.2, 0.5])
}

@Test @MainActor func manualChangesAndDisconnectedOutputsAreLeftAlone() throws {
  for change: Float? in [0.8, 0, nil] {
    let voice = runtime()
    let speaker = PlaybackSpeaker()
    let headset = PlaybackSpeaker()
    voice.playback.output = { speaker }
    try voice.execute(.start)
    #expect(speaker.volume == 0.2)
    speaker.volume = change
    voice.playback.output = { headset }
    try voice.execute(.cancel)
    #expect(speaker.writes == [0.2])
    #expect(speaker.volume == change)
    #expect(headset.writes.isEmpty)
  }
}

@Test @MainActor func onlyARealReductionChangesThePlaybackSpeaker() throws {
  for volume: Float? in [0, nil, .nan, -0.5, 1.5] {
    let voice = runtime()
    let device = PlaybackSpeaker()
    device.volume = volume
    voice.playback.output = { device }
    try voice.execute(.start)
    try voice.execute(.cancel)
    #expect(device.writes.isEmpty)
  }
  for option in ["option('playback', 'off')", "option('playback_volume', 1)"] {
    let voice = runtime()
    voice.settings = try config(option)
    voice.playback.output = {
      Issue.record("Playback is unchanged")
      return nil
    }
    try voice.execute(.start)
    try voice.execute(.cancel)
  }
}

@Test(.timeLimit(.minutes(1)), arguments: [VoiceFailure.invalidAudio, .tooLong]) @MainActor
func recordingErrorsAndTimeoutsRestorePlaybackOnce(_ error: VoiceFailure) async throws {
  let voice = runtime()
  var attempts = 0
  voice.capture = { _ in
    attempts += 1
    let (audio, feed) = AsyncThrowingStream<Data, any Error>.makeStream()
    if error == .invalidAudio { feed.finish(throwing: error) }
    return (audio, { feed.finish() })
  }
  let device = PlaybackSpeaker()
  voice.playback.output = { device }
  if error == .tooLong { voice.limit = .milliseconds(5) }
  try voice.execute(.start)
  try await waitForVoice { voice.state.dictation.phase == .idle }
  #expect(attempts == (error == .invalidAudio ? 3 : 1))
  #expect(voice.state.failure == error)
  try voice.execute(.cancel)
  #expect(device.writes == [0.2, 0.5])
}

@Test @MainActor func unavailableTransportUsesTheAppVolumeUntilRelease() throws {
  let voice = runtime()
  let speaker = PlaybackSpeaker()
  voice.playback.output = { speaker }
  voice.settings = try config(
    "option('playback', 'pause') app('private.app',{playback_volume = 0.26})")
  try voice.execute(.start)
  #expect(speaker.writes == [0.13])
  try voice.execute(.stop)
  #expect(speaker.writes == [0.13, 0.5])
}
