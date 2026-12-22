import AVFoundation
import Foundation
import HyprVoice
import Testing

@Test(.timeLimit(.minutes(1)), arguments: ["apple-dictation", "apple", "openai-live"])
@MainActor func onlyAppleDictationReceivesTrailingSilence(_ model: String) async throws {
  let profile = try config("option('model', '\(model)')").profile(for: "editor")
  let samples = Data([0, 60])
  let take = SpeechTake(
    profile: profile,
    live: { audio, _, _ in
      var received = Data()
      for await bytes in audio { received.append(bytes) }
      let silence = model == "apple-dictation" ? Data(count: 8_000) : Data()
      #expect(received == samples + silence)
      return "Done"
    }, partial: { _ in }, unavailable: { _ in })
  _ = try take.append(samples)
  let result = try await take.finish { _, _ in
    Issue.record("Unexpected second pass")
    return ""
  }
  #expect(result == "Done")
}

private let endingAudio = ProcessInfo.processInfo.environment["HYPRVOICE_DICTATION_END_AUDIO"]

/// The synthesized sentence ends immediately after “testen”. Do not wait after the last buffer.
@Test(.enabled(if: endingAudio != nil), .timeLimit(.minutes(1))) @MainActor
func appleDictationFinishesTheLastWordOnRelease() async throws {
  let path = try #require(endingAudio)
  let file = try AVAudioFile(
    forReading: URL(fileURLWithPath: path), commonFormat: .pcmFormatInt16, interleaved: false)
  try #require(file.processingFormat.channelCount == 1 && file.processingFormat.sampleRate == 16000)
  let voice = runtime()
  voice.settings = try config(#"app("private.app", {model="apple-dictation", locale="de-DE"})"#)
  let (audio, feed) = AsyncThrowingStream<Data, any Error>.makeStream()
  voice.capture = { _ in (audio, { feed.finish() }) }
  var inserted: [String] = []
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
    if file.framePosition < file.length { try await Task.sleep(for: .milliseconds(95)) }
  }
  try voice.hold(.stop)
  try await waitForVoice { voice.state.dictation.phase == .idle }
  #expect(voice.state.failure == nil)
  try #require(inserted.count == 1)
  #expect(inserted[0].contains("heute noch testen"))
}
