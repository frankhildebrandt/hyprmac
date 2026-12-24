import AVFoundation
import Foundation
import HyprDictation
import HyprIPC
import HyprVoice
import Testing

private let testAudio = ProcessInfo.processInfo.environment["HYPRVOICE_TEST_AUDIO"]

/// Splits a 16-bit mono recording at 16 kHz into tenths of a second.
func portions(of path: String) throws -> [Data] {
  let file = try AVAudioFile(
    forReading: URL(fileURLWithPath: path), commonFormat: .pcmFormatInt16, interleaved: false)
  try #require(file.processingFormat.channelCount == 1 && file.processingFormat.sampleRate == 16000)
  var portions = [Data]()
  while file.framePosition < file.length {
    let buffer = try #require(
      AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: 1600))
    try file.read(into: buffer)
    let samples = try #require(buffer.int16ChannelData)
    portions.append(Data(bytes: samples[0], count: Int(buffer.frameLength) * 2))
  }
  return portions
}

/// Only the Apple recognizer is real. Audio comes from a signed 16-bit mono WAV at 16 kHz.
@Test(
  .enabled(if: testAudio != nil), .timeLimit(.minutes(1)), .serialized,
  arguments: [false, true]) @MainActor
func appleSpeechRecognizesSyntheticGermanBeforeAndAfterRelease(interrupted: Bool) async throws {
  let path = try #require(testAudio)
  let recording = try portions(of: path)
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
  let inserted = Insertions()
  voice.insert = inserted.insert
  var key = RightOption()
  #expect(key.receive(.down) == nil)
  let start = key.receive(.threshold)
  try voice.hold(#require(start))
  defer { try? _ = voice.execute(.cancel) }
  var live = false
  var input = first.continuation
  for (index, portion) in recording.enumerated() {
    if interrupted && index == recording.count / 2 {
      input.finish(throwing: VoiceFailure.invalidAudio)
      input = second.continuation
    }
    input.yield(portion)
    try await Task.sleep(for: .milliseconds(95))
    let words = voice.state.words
    if words.contains("Heute"), !words.contains("Datei") { live = true }
  }
  #expect(live)
  #expect(attempts == (interrupted ? 2 : 1))
  #expect(inserted.words.isEmpty)
  let stop = key.receive(.up)
  try voice.hold(#require(stop))
  try await waitForVoice { voice.state.dictation.phase == .idle }
  #expect(voice.state.failure == nil)
  try #require(inserted.words.count == 1)
  let text = inserted.words[0]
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
  let recording = try portions(of: path)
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
  let inserted = Insertions()
  voice.insert = inserted.insert
  try voice.hold(.start)
  defer { try? _ = voice.execute(.cancel) }
  for portion in recording {
    feed.yield(portion)
    try await Task.sleep(for: .milliseconds(95))
  }
  #expect(!voice.state.words.isEmpty)
  #expect(inserted.words.isEmpty)
  try voice.hold(.stop)
  try await waitForVoice { voice.state.dictation.phase == .idle }
  #expect(voice.state.failure == nil)
  #expect(inserted.words.count == 1)
  if let field { #expect(field.queries.count == 1) }
  #expect(inserted.words.first?.contains(name) == true)
}
