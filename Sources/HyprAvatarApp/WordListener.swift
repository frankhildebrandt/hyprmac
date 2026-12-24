import AVFAudio
import CoreMedia
import Foundation
import HyprAvatarControl
import HyprIPC
import Speech
import Synchronization

/// Hears when each word of a recording is spoken. macOS does this on the device.
enum WordListener {
  private static let patience = 10.0

  /// Wait for the words. This belongs on a background queue. Only a speech model that is already installed is used.
  @Sendable static func hear(_ recording: Recording, language: String) throws -> [HeardWord] {
    guard !recording.samples.isEmpty else { return [] }
    let file = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString + ".wav")
    try recording.wav.write(to: file)
    defer { try? FileManager.default.removeItem(at: file) }
    return try wait(patience) { try await words(in: file, language: language) }
  }

  /// What the work has found within this time. Its failure and a delay are errors.
  static func wait(
    _ seconds: Double, for work: @escaping @Sendable () async throws -> [HeardWord]
  ) throws -> [HeardWord] {
    let result = Mutex<Result<[HeardWord], any Error>>(
      .failure(CommandError("macOS did not find the words in time")))
    let done = DispatchSemaphore(value: 0)
    let task = Task(priority: .utility) {
      defer { done.signal() }
      let heard: Result<[HeardWord], any Error>
      do { heard = .success(try await work()) } catch { heard = .failure(error) }
      result.withLock { $0 = heard }
    }
    let isLate = done.wait(timeout: .now() + seconds) == .timedOut
    defer { if isLate { task.cancel() } }
    return try result.withLock { try $0.get() }
  }

  private static func words(in file: URL, language: String) async throws -> [HeardWord] {
    guard SpeechTranscriber.isAvailable,
      let locale = await SpeechTranscriber.supportedLocale(
        equivalentTo: Locale(identifier: language)),
      await SpeechTranscriber.installedLocales.contains(locale)
    else { return [] }
    try await AssetInventory.reserve(locale: locale)
    let transcriber = SpeechTranscriber(
      locale: locale, transcriptionOptions: [], reportingOptions: [],
      attributeOptions: [.audioTimeRange])
    let analyzer = SpeechAnalyzer(modules: [transcriber])
    async let words = transcriber.results.reduce(into: [HeardWord]()) { $0 += heard($1.text) }
    let end = try await analyzer.analyzeSequence(from: AVAudioFile(forReading: file))
    if let end { try await analyzer.finalizeAndFinish(through: end) }
    return try await words
  }

  private static func heard(_ text: AttributedString) -> [HeardWord] {
    text.runs.compactMap { run in
      run.audioTimeRange.map {
        HeardWord(
          text: String(text[run.range].characters),
          span: Span(start: $0.start.seconds, end: $0.end.seconds))
      }
    }
  }
}
