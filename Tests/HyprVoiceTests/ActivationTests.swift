import Foundation
import HyprDictation
import HyprIPC
import HyprVoice
import Observation
import Testing

/// Feeds one level per tenth of a second and returns the first decision with its time.
private func decide(_ parts: (level: Double, seconds: Double)...) -> (SpeechPause.Decision, Double)?
{
  var pause = SpeechPause()
  var time = 0.0
  for part in parts {
    for _ in 0..<Int(part.seconds * 10) {
      time += 0.1
      if let decision = pause.record(part.level, at: time) { return (decision, time) }
    }
  }
  return nil
}

@Test func aPauseAfterSpeechFinishesTheDictation() throws {
  let (decision, time) = try #require(decide((0.05, 1), (0.4, 3), (0.05, 5)))
  #expect(decision == .finish)
  #expect((5.8...6.3).contains(time))
}

@Test func aShortBreathOrASteadyFanDoesNotFinishTheDictation() throws {
  #expect(decide((0.05, 1), (0.4, 2), (0.05, 1), (0.4, 2)) == nil)
  let (decision, time) = try #require(decide((0.2, 1), (0.6, 3), (0.2, 5)))
  #expect(decision == .finish)
  #expect((5.8...6.3).contains(time))
}

@Test func silenceAfterTheActivationWordCancelsTheDictation() throws {
  let (decision, time) = try #require(decide((0.05, 20)))
  #expect(decision == .cancel)
  #expect((5.8...6.3).contains(time))
}

/// Every look at this clock moves it forward.
@MainActor @Observable private final class Clock {
  private(set) var time = 0.0
  func advance(_ seconds: Double) -> Double {
    time += seconds
    return time
  }
}

@MainActor @Observable private final class Room {
  var opened = 0
  var closed = 0
  var heard = 0
  @ObservationIgnored let listener = ActivationListener()

  init(spot: @escaping ActivationListener.Spot) {
    listener.capture = { [unowned self] in
      opened += 1
      let (audio, feed) = AsyncThrowingStream<Data, any Error>.makeStream()
      return (
        audio,
        { [unowned self] in
          closed += 1
          feed.finish()
        }
      )
    }
    listener.spot = spot
    listener.heard = { [unowned self] in heard += 1 }
    listener.retry = .milliseconds(10)
  }
}

@Test(.timeLimit(.minutes(1))) @MainActor
func theListenerReleasesTheMicrophoneBeforeItReportsTheWord() async throws {
  let room = Room { _, _ in }
  room.listener.heard = { [unowned room] in
    #expect(room.closed == room.opened)
    room.heard += 1
  }
  room.listener.update(.standard)
  room.listener.update(.standard)
  try await waitForVoice { room.heard == 1 }
  #expect(room.opened == 1)
  room.listener.update(nil)
  room.listener.update(.standard)
  try await waitForVoice { room.heard == 2 }
}

@Test(.timeLimit(.minutes(1))) @MainActor
func theListenerStopsAtOnceAndReportsNothingAfterwards() async throws {
  let room = Room { _, audio in for try await _ in audio {} }
  room.listener.update(.standard)
  try await waitForVoice { room.opened == 1 }
  room.listener.update(nil)
  #expect(room.closed == 1)
  try await Task.sleep(for: .milliseconds(50))
  #expect(room.heard == 0)
  #expect(room.opened == 1)
}

@Test(.timeLimit(.minutes(1))) @MainActor
func aLostMicrophoneIsOpenedAgain() async throws {
  let room = Room { _, _ in throw VoiceFailure.microphone }
  room.listener.update(.standard)
  try await waitForVoice { room.opened >= 3 }
  room.listener.update(nil)
  #expect(room.heard == 0)
}

@Test(.timeLimit(.minutes(1))) @MainActor
func theActivationWordStartsADictationThatEndsWithSilence() async throws {
  let voice = runtime()
  let (audio, feed) = AsyncThrowingStream<Data, any Error>.makeStream()
  voice.capture = { _ in (audio, { feed.finish() }) }
  let inserted = Insertions()
  voice.insert = inserted.insert
  let clock = Clock()
  voice.clock = { clock.advance(0.5) }
  try voice.activate()
  for level in [0, 0, 60, 60, 60, 0, 0, 0, 0, 0, 0] { feed.yield(Data([0, UInt8(level)])) }
  try await waitForVoice { voice.state.dictation.phase == .idle }
  #expect(inserted.words == ["Geheime Nachricht"])
}

@Test(.timeLimit(.minutes(1))) @MainActor
func aHeldDictationDoesNotEndWithSilence() async throws {
  let voice = runtime()
  let (audio, feed) = AsyncThrowingStream<Data, any Error>.makeStream()
  voice.capture = { _ in (audio, { feed.finish() }) }
  let clock = Clock()
  voice.clock = { clock.advance(5) }
  try voice.activate()
  try voice.execute(.cancel)
  let (held, sound) = AsyncThrowingStream<Data, any Error>.makeStream()
  voice.capture = { _ in (held, { sound.finish() }) }
  try voice.hold(.start)
  for _ in 0..<10 { sound.yield(Data([0, 0])) }
  try await waitForVoice { clock.time >= 50 }
  #expect(voice.state.dictation.phase == .listening)
  try voice.hold(.cancel)
}

@Test @MainActor func theActivationWordIsOffUntilLuaOrTheSettingsTurnItOn() throws {
  #expect(try config("").activation == nil)
  #expect(try config("option('activation', 'on')").activation == .standard)
  #expect(try config("option('activation', 'Hey Axo')").activation?.text == "Hey Axo")
  #expect(throws: CommandError.self) { try config("option('activation', 'Computer')") }
  #expect(throws: CommandError.self) { try config("app('chat', {activation='on'})") }
  let setup = VoiceSetup()
  setup.settings = try config("option('activation', 'Hey Axo')")
  try setup.offer(["voice.preference", "activation", "off"])
  #expect(setup.effective.activation?.text == "Hey Axo")
  setup.acceptChange()
  #expect(setup.effective.activation == nil)
  setup.overrides.activation = true
  #expect(setup.effective.activation?.text == "Hey Axo")
  setup.settings = try config("")
  #expect(setup.effective.activation == .standard)
  #expect(throws: CommandError.self) {
    try setup.offer(["voice.preference", "activation", "Hey Axo"])
  }
}

@Test @MainActor func theListenerOnlyWaitsWhileADictationCouldStart() throws {
  let voice = runtime()
  #expect(voice.canActivate)
  try voice.execute(.start)
  #expect(!voice.canActivate)
  try voice.execute(.cancel)
  #expect(voice.canActivate)
  voice.state.pending = "Rest"
  #expect(!voice.canActivate)
}

@Test(.timeLimit(.minutes(1))) @MainActor
func aChangedPhraseRestartsTheListener() async throws {
  let room = Room { phrase, audio in
    if phrase == .standard { for try await _ in audio {} }
  }
  room.listener.update(.standard)
  try await waitForVoice { room.opened == 1 }
  room.listener.update(try ActivationPhrase("Hey Axo"))
  try await waitForVoice { room.heard == 1 }
  #expect(room.opened == 2)
  #expect(room.closed == 2)
}
