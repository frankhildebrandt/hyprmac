import AVFoundation
import Foundation
import HyprIPC
import HyprVoice
import Testing

private let testAudio = ProcessInfo.processInfo.environment["HYPRVOICE_TEST_AUDIO"]

/// Only the Apple recognizer is real. Audio comes from a signed 16-bit mono WAV at 16 kHz.
@Test(.enabled(if: testAudio != nil), .timeLimit(.minutes(1))) @MainActor
func appleSpeechRecognizesSyntheticGermanBeforeAndAfterRelease() async throws {
  let path = try #require(testAudio)
  let file = try AVAudioFile(
    forReading: URL(fileURLWithPath: path), commonFormat: .pcmFormatInt16, interleaved: false)
  try #require(file.processingFormat.channelCount == 1 && file.processingFormat.sampleRate == 16000)
  let (audio, input) = AsyncThrowingStream<Data, any Error>.makeStream()
  let voice = runtime()
  voice.settings = try config(
    """
    bind("rightalt", "voice.hold")
    app("private.app", {model="apple", locale="de-DE"})
    replace("private.app", "Datei", "Testdokument")
    """)
  voice.live = AppleSpeech.transcribe
  voice.capture = { (audio, { input.finish() }) }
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
  while file.framePosition < file.length {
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
  #expect(inserted.isEmpty)
  let stop = key.receive(.up)
  try voice.hold(#require(stop))
  let deadline = ContinuousClock.now.advanced(by: .seconds(15))
  while voice.state.dictation.phase != .idle, .now < deadline {
    try await Task.sleep(for: .milliseconds(5))
  }
  #expect(voice.state.failure == nil)
  try #require(inserted.count == 1)
  let text = inserted[0]
  #expect(text.contains("Heute"))
  #expect(text.components(separatedBy: "schöner Tag").count == 2)
  #expect(text.contains("Testdokument"))
  #expect(voice.state.words.isEmpty)
}
