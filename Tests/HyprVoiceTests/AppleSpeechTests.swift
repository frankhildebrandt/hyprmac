import AVFoundation
import Foundation
import HyprDictation
import HyprIPC
import HyprVoice
import Testing

private let testAudio = ProcessInfo.processInfo.environment["HYPRVOICE_TEST_AUDIO"]

/// Only the Apple recognizer is real. Audio comes from a signed 16-bit mono WAV at 16 kHz.
@Test(
  .enabled(if: testAudio != nil), .timeLimit(.minutes(1)), .serialized,
  arguments: [false, true]) @MainActor
func appleSpeechRecognizesSyntheticGermanBeforeAndAfterRelease(interrupted: Bool) async throws {
  let path = try #require(testAudio)
  let file = try AVAudioFile(
    forReading: URL(fileURLWithPath: path), commonFormat: .pcmFormatInt16, interleaved: false)
  try #require(file.processingFormat.channelCount == 1 && file.processingFormat.sampleRate == 16000)
  let first = AsyncThrowingStream<Data, any Error>.makeStream()
  let second = AsyncThrowingStream<Data, any Error>.makeStream()
  var attempts = 0
  let voice = runtime()
  voice.settings = try config(
    """
    bind("rightalt", "voice.hold")
    app("private.app", {model="apple", locale="de-DE"})
    replace("private.app", "Datei", "Testdokument")
    """)
  voice.live = AppleSpeech.transcribe
  voice.capture = { _ in
    attempts += 1
    let pipe = attempts == 1 ? first : second
    return (pipe.stream, { pipe.continuation.finish() })
  }
  var inserted = [String]()
  voice.insert = { _, text in
    inserted.append(text)
    return true
  }
  var key = RightOption()
  #expect(key.receive(.down) == nil)
  let start = key.receive(.threshold)
  try voice.hold(#require(start))
  defer { try? _ = voice.execute(.cancel) }
  var live = false
  var input = first.continuation
  var shouldInterrupt = interrupted
  while file.framePosition < file.length {
    if shouldInterrupt && file.framePosition >= file.length / 2 {
      input.finish(throwing: VoiceFailure.invalidAudio)
      input = second.continuation
      shouldInterrupt = false
    }
    let buffer = try #require(
      AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: 1600))
    try file.read(into: buffer)
    let samples = try #require(buffer.int16ChannelData)
    input.yield(Data(bytes: samples[0], count: Int(buffer.frameLength) * 2))
    try await Task.sleep(for: .milliseconds(95))
    let words = voice.state.words
    if words.contains("Heute"), !words.contains("Datei") { live = true }
  }
  #expect(live)
  #expect(attempts == (interrupted ? 2 : 1))
  #expect(inserted.isEmpty)
  let stop = key.receive(.up)
  try voice.hold(#require(stop))
  try await waitForVoice { voice.state.dictation.phase == .idle }
  #expect(voice.state.failure == nil)
  try #require(inserted.count == 1)
  let text = inserted[0]
  #expect(text.contains("Heute"))
  #expect(text.components(separatedBy: "schöner Tag").count == 2)
  #expect(text.contains("Testdokument"))
  #expect(voice.state.words.isEmpty)
}

private let dictationAudio = ProcessInfo.processInfo.environment["HYPRVOICE_DICTATION_AUDIO"]

/// No aliases: the spelling has to come from the local recognizer itself.
@Test(
  .enabled(if: dictationAudio != nil), .serialized, .timeLimit(.minutes(1)),
  arguments: ["Sabrina Maier", "Sabrina Meyer"], [false, true]) @MainActor
func appleDictationRecognizesSyntheticNames(_ name: String, fromField: Bool) async throws {
  let path = try #require(dictationAudio)
  let file = try AVAudioFile(
    forReading: URL(fileURLWithPath: path), commonFormat: .pcmFormatInt16, interleaved: false)
  try #require(file.processingFormat.channelCount == 1 && file.processingFormat.sampleRate == 16000)
  let voice = runtime()
  voice.settings = try config(
    """
    app("private.app", {model="apple-dictation", locale="de-DE"})
    \(fromField ? "" : #"word("private.app", "\#(name)")"#)
    word("private.app", "Markus Schmitt")
    word("private.app", "Meier Consulting")
    """)
  let field = fromField ? contextField(voice, "Notiz für \(name).") : nil
  let (audio, feed) = AsyncThrowingStream<Data, any Error>.makeStream()
  voice.capture = { _ in (audio, { feed.finish() }) }
  var inserted = [String]()
  voice.insert = { _, words in
    inserted.append(words)
    return true
  }
  try voice.hold(.start)
  defer { try? _ = voice.execute(.cancel) }
  while file.framePosition < file.length {
    let buffer = try #require(
      AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: 1600))
    try file.read(into: buffer)
    let samples = try #require(buffer.int16ChannelData)
    feed.yield(Data(bytes: samples[0], count: Int(buffer.frameLength) * 2))
    try await Task.sleep(for: .milliseconds(95))
  }
  #expect(!voice.state.words.isEmpty)
  #expect(inserted.isEmpty)
  try voice.hold(.stop)
  try await waitForVoice { voice.state.dictation.phase == .idle }
  #expect(voice.state.failure == nil)
  #expect(inserted.count == 1)
  if let field { #expect(field.queries.count == 1) }
  #expect(inserted.first?.contains(name) == true)
}
