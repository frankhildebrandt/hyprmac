import AVFoundation
import Speech

package enum AppleSpeech: CaseIterable {
  case standard, dictation

  /// Live previews always use speech assets already installed on this device.
  package static func transcribe(
    _ audio: AsyncStream<Data>, locale: String,
    partial: @escaping @Sendable (String) -> Void
  ) async throws -> String {
    guard let resolved = await standard.supported(locale),
      await SpeechTranscriber.installedLocales.contains(resolved)
    else { throw VoiceFailure.speechUnavailable }
    try Task.checkCancellation()
    let module = SpeechTranscriber(locale: resolved, preset: .progressiveTranscription)
    return try await analyze(module, audio, partial: partial) { $0.text }
  }

  static func withHints(_ words: [String]) -> SpeechTake.Live {
    { audio, locale, partial in
      guard let resolved = await dictation.supported(locale),
        await DictationTranscriber.installedLocales.contains(resolved)
      else { throw VoiceFailure.speechUnavailable }
      try Task.checkCancellation()
      let module = DictationTranscriber(locale: resolved, preset: .progressiveLongDictation)
      return try await analyze(module, audio, words: words, partial: partial) { $0.text }
    }
  }

  private static func analyze<Module: SpeechModule>(
    _ module: Module, _ audio: AsyncStream<Data>, words: [String] = [],
    partial: @escaping @Sendable (String) -> Void,
    transcription: @escaping @Sendable (Module.Result) -> AttributedString
  ) async throws -> String {
    let analyzer = SpeechAnalyzer(modules: [module])
    if !words.isEmpty {
      let context = AnalysisContext()
      context.contextualStrings = [.general: words]
      try await analyzer.setContext(context)
    }
    let output = Task {
      var text = Transcript()
      for try await result in module.results {
        try Task.checkCancellation()
        let current = text.receive(
          String(transcription(result).characters), startingAt: result.range.start.seconds,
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
