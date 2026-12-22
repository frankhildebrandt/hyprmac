import AVFoundation
import Foundation
import HyprVoice
import Synchronization
import Testing

private let testAudio = ProcessInfo.processInfo.environment["HYPRVOICE_TEST_AUDIO"]

@Test(.enabled(if: testAudio != nil), .timeLimit(.minutes(1)))
func appleSpeechRecognizesSyntheticGermanBeforeAndAfterRelease() async throws {
  let path = try #require(testAudio)
  let file = try AVAudioFile(
    forReading: URL(fileURLWithPath: path), commonFormat: .pcmFormatInt16, interleaved: false)
  let (audio, input) = AsyncStream<Data>.makeStream()
  let previews = Mutex<[String]>([])
  let task = Task {
    try await AppleSpeech.transcribe(audio, locale: "de-DE") { text in
      previews.withLock { $0.append(text) }
    }
  }
  defer {
    input.finish()
    task.cancel()
  }
  while file.framePosition < file.length {
    let buffer = try #require(
      AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: 1600))
    try file.read(into: buffer)
    let samples = try #require(buffer.int16ChannelData)
    input.yield(Data(bytes: samples[0], count: Int(buffer.frameLength) * 2))
    try await Task.sleep(for: .milliseconds(90))
  }
  let live = previews.withLock { $0 }
  input.finish()
  let text = try await task.value
  #expect(live.contains { $0.contains("Heute") && !$0.contains("Datei") })
  #expect(text.contains("Heute"))
  #expect(text.components(separatedBy: "schöner Tag").count == 2)
  #expect(text.contains("Datei"))
}
