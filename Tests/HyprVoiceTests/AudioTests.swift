import AVFoundation
import Foundation
import HyprConfig
import HyprVoice
import Testing

private func capturePacket(_ data: Data) throws -> CMSampleBuffer {
  let pcm = try #require(
    AVAudioFormat(
      commonFormat: .pcmFormatInt16, sampleRate: 16_000, channels: 1, interleaved: false))
  let buffer = try CMBlockBuffer(length: data.count)
  try data.withUnsafeBytes { try buffer.replaceDataBytes(with: $0) }
  return try CMSampleBuffer(
    dataBuffer: buffer, formatDescription: pcm.formatDescription, numSamples: data.count / 2,
    sampleTimings: [], sampleSizes: [2])
}

@Test func anAudioCallbackAfterReleaseIsHarmless() throws {
  let (_, feed) = AsyncThrowingStream<Data, any Error>.makeStream()
  feed.finish()
  let sample = try capturePacket(Data([0, 60]))
  try CaptureFormat.forward(sample, model: .apple, to: feed)
}

@Test func anIncompleteRecordingDoesNotClaimTheMicrophoneChanged() {
  let message = VoiceFailure.invalidAudio.message(AppText(.en))
  #expect(message == "The recording was incomplete. Please try again.")
}

@Test func emptyAudioMarkersPreserveTheSamplesBetweenThem() async throws {
  let (audio, feed) = AsyncThrowingStream<Data, any Error>.makeStream()
  let marker = try CMSampleBuffer(
    dataBuffer: nil, formatDescription: nil, numSamples: 0, sampleTimings: [], sampleSizes: [])
  let data = Data([13, 51, 0, 60])
  try CaptureFormat.forward(marker, model: .apple, to: feed)
  try CaptureFormat.forward(capturePacket(data), model: .apple, to: feed)
  try CaptureFormat.forward(marker, model: .apple, to: feed)
  feed.finish()
  let received = try await audio.reduce(into: [Data]()) { $0.append($1) }
  #expect(received == [data])
}

@Test func aFullCaptureQueueDoesNotSilentlyLoseAudio() async throws {
  let (audio, feed) = AsyncThrowingStream<Data, any Error>.makeStream(
    bufferingPolicy: .bufferingOldest(1))
  let sample = try capturePacket(Data([13, 51]))
  try CaptureFormat.forward(sample, model: .apple, to: feed)
  #expect(throws: VoiceFailure.invalidAudio) {
    try CaptureFormat.forward(sample, model: .apple, to: feed)
  }
  feed.finish()
  var packets = audio.makeAsyncIterator()
  let bytes = try await packets.next()
  #expect(bytes == Data([13, 51]))
}

@Test func aTruncatedSampleIsNotAnEmptyMarker() throws {
  let malformed = try capturePacket(Data([13, 51, 9]))
  let channel = AsyncThrowingStream<Data, any Error>.makeStream()
  #expect(throws: VoiceFailure.invalidAudio) {
    try CaptureFormat.forward(malformed, model: .apple, to: channel.continuation)
  }
}

@Test func recordedAudioRoundTripsAsMono16BitWaveForEveryModel() throws {
  let file = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString + ".wav")
  defer { try? FileManager.default.removeItem(at: file) }
  var recording = Recording()
  let samples = Data([0, 0, 1, 0, 2, 0, 0xff, 0x7f, 0, 0x80])
  _ = try recording.append(samples.prefix(2))
  _ = try recording.append(samples.dropFirst(2))
  try recording.wave.write(to: file)
  let audio = try AVAudioFile(forReading: file, commonFormat: .pcmFormatInt16, interleaved: false)
  #expect(audio.fileFormat.sampleRate == 16_000)
  #expect(audio.fileFormat.channelCount == 1)
  #expect(audio.length == 5)
  let buffer = try #require(AVAudioPCMBuffer(pcmFormat: audio.processingFormat, frameCapacity: 5))
  try audio.read(into: buffer)
  let content = try #require(buffer.int16ChannelData)
  #expect(Data(bytes: content[0], count: 10) == samples)
}

@Test func metersFollowTheAudioAndRejectIncompleteOrOverlongSamples() throws {
  var clip = Recording()
  let silent = try clip.append(Data(count: 320))
  let quiet = try clip.append(Data([0, 1, 0, 255]))
  let loud = try clip.append(Data([0, 128, 255, 127]))
  #expect(silent == 0)
  #expect(quiet > 0 && quiet < loud)
  #expect(loud <= 1)
  #expect(throws: (any Error).self) { try clip.append(Data([1])) }
  #expect(throws: (any Error).self) { try clip.append(Data(count: 300 * 32_000)) }
  #expect(clip.wave.count == 44 + 328)
}

@Test func progressiveResultsReplaceUnconfirmedWordsAndKeepEarlierSentences() {
  var transcript = Transcript()
  #expect(transcript.receive("Wir sehen", startingAt: 0, confirmed: false) == "Wir sehen")
  #expect(transcript.final.isEmpty)
  #expect(transcript.receive("Wir senden.", startingAt: 0, confirmed: true) == "Wir senden.")
  #expect(transcript.receive(" Die D", startingAt: 2, confirmed: false) == "Wir senden. Die D")
  #expect(transcript.final == "Wir senden.")
  #expect(
    transcript.receive(" Die Datei", startingAt: 2, confirmed: false) == "Wir senden. Die Datei")
  #expect(
    transcript.receive(" Die Datei.", startingAt: 2, confirmed: true) == "Wir senden. Die Datei.")
  #expect(transcript.final == "Wir senden. Die Datei.")
}

@Test func changingInputDevicesCannotProduceMislabeledSpeechAudio() throws {
  for (rate, channels, encoding, accepted) in [
    (16_000.0, AVAudioChannelCount(1), AVAudioCommonFormat.pcmFormatInt16, true),
    (48_000, 1, .pcmFormatInt16, false), (16_000, 2, .pcmFormatInt16, false),
    (16_000, 1, .pcmFormatFloat32, false),
  ] {
    let format = try #require(
      AVAudioFormat(
        commonFormat: encoding,
        sampleRate: rate, channels: channels, interleaved: false))
    #expect(CaptureFormat.accepts(format.streamDescription.pointee, model: .apple) == accepted)
  }
}

@Test func onlyTheRealtimeModelCapturesMonoPCMAt24kHz() throws {
  for model in VoiceModel.allCases {
    let expected = model == .openaiLive ? 24_000 : 16_000
    #expect(model.sampleRate == expected)
    for rate in [16_000, 24_000] {
      let format = try #require(
        AVAudioFormat(
          commonFormat: .pcmFormatInt16, sampleRate: Double(rate), channels: 1,
          interleaved: true))
      #expect(
        CaptureFormat.accepts(format.streamDescription.pointee, model: model) == (expected == rate))
    }
  }
}
