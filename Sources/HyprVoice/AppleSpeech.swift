import AVFoundation
import Speech

package enum AppleSpeech {
  static func supported(_ language: String) async -> Locale? {
    guard SpeechTranscriber.isAvailable,
      let locale = await SpeechTranscriber.supportedLocale(
        equivalentTo: Locale(identifier: language))
    else { return nil }
    return locale
  }

  /// Live previews always use speech assets already installed on this device.
  package static func transcribe(
    _ audio: AsyncStream<Data>, locale: String,
    partial: @escaping @Sendable (String) -> Void
  ) async throws -> String {
    guard let resolved = await supported(locale),
      await SpeechTranscriber.installedLocales.contains(resolved)
    else { throw VoiceFailure.speechUnavailable }
    try Task.checkCancellation()
    let module = SpeechTranscriber(locale: resolved, preset: .progressiveTranscription)
    let analyzer = SpeechAnalyzer(modules: [module])
    let output = Task {
      var text = Transcript()
      for try await result in module.results {
        try Task.checkCancellation()
        let current = text.receive(
          String(result.text.characters), startingAt: result.range.start.seconds,
          confirmed: result.isFinal)
        partial(current)
      }
      return text.final
    }
    return try await withTaskCancellationHandler {
      do {
        try await analyzer.start(inputSequence: audio.map { try input($0) })
        try await analyzer.finalizeAndFinishThroughEndOfInput()
        return try await output.value
      } catch {
        output.cancel()
        await analyzer.cancelAndFinishNow()
        throw VoiceFailure.speechUnavailable
      }
    } onCancel: {
      output.cancel()
      Task { await analyzer.cancelAndFinishNow() }
    }
  }

  private static func input(_ bytes: Data) throws -> AnalyzerInput {
    let count = AVAudioFrameCount(bytes.count / 2)
    guard count > 0, bytes.count.isMultiple(of: 2),
      let format = AVAudioFormat(
        commonFormat: .pcmFormatInt16,
        sampleRate: Double(Recording.sampleRate), channels: 1, interleaved: false),
      let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: count),
      let samples = buffer.int16ChannelData
    else { throw VoiceFailure.invalidAudio }
    bytes.copyBytes(to: UnsafeMutableRawBufferPointer(start: samples[0], count: bytes.count))
    buffer.frameLength = count
    return AnalyzerInput(buffer: buffer)
  }
}
