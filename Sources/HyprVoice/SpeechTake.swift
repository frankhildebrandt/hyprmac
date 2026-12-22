import Foundation

@MainActor package final class SpeechTake {
  package typealias Live =
    @Sendable (
      AsyncStream<Data>, String, @escaping @Sendable (String) -> Void
    ) async throws -> String

  private let profile: VoiceProfile
  private let feed: AsyncStream<Data>.Continuation
  private let preview: Task<String, any Error>
  private var clip: Recording
  private var ended = false

  package init(
    profile: VoiceProfile, live: @escaping Live, partial: @escaping @Sendable (String) -> Void,
    unavailable: @escaping @Sendable (VoiceFailure) -> Void
  ) {
    self.profile = profile
    clip = Recording(model: profile.model)
    let (stream, feed) = AsyncStream<Data>.makeStream(
      bufferingPolicy: profile.model == .openaiLive ? .bufferingOldest(256) : .unbounded)
    self.feed = feed
    preview = Task {
      do { return try await live(stream, profile.locale, partial) } catch {
        feed.finish()
        if !Task.isCancelled { unavailable(error as? VoiceFailure ?? .recognizer) }
        throw error
      }
    }
  }

  func inputInterrupted() { clip.beginNewSegment() }

  package func append(_ bytes: Data) throws -> Double {
    guard !ended else { throw CancellationError() }
    let level = try clip.append(bytes)
    if case .dropped = feed.yield(bytes) {
      cancel()
      throw VoiceFailure.service
    }
    return level
  }
  package func finish(
    process: @MainActor (String) async -> String = { $0 },
    using recognize: @Sendable (Data, VoiceProfile) async throws -> String
  )
    async throws -> String
  {
    guard !ended else { throw CancellationError() }
    ended = true
    try Task.checkCancellation()
    guard clip.hasSignal else {
      cancel()
      return ""
    }
    if profile.model == .appleDictation {
      // Flush the last word with 250 ms of silent PCM16 without extending microphone capture.
      feed.yield(Data(count: profile.model.sampleRate / 4 * MemoryLayout<Int16>.size))
    }
    feed.finish()
    let raw: String
    if profile.model.streamsFinalText {
      raw = try await preview.value
    } else {
      preview.cancel()
      raw = try await recognize(clip.wave, profile)
    }
    try Task.checkCancellation()
    return profile.format(await process(raw))
  }
  package func cancel() {
    ended = true
    preview.cancel()
    feed.finish()
  }
}
