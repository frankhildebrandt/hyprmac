import Foundation

@MainActor package final class SpeechTake {
  package typealias Live =
    @Sendable (
      AsyncStream<Data>, String, @escaping @Sendable (String) -> Void
    ) async throws -> String

  private let profile: VoiceProfile
  private let feed: AsyncStream<Data>.Continuation
  private let preview: Task<String, any Error>
  private var clip = Recording()
  private var ended = false

  package init(
    profile: VoiceProfile, live: @escaping Live, partial: @escaping @Sendable (String) -> Void,
    unavailable: @escaping @Sendable () -> Void
  ) {
    self.profile = profile
    let (stream, feed) = AsyncStream<Data>.makeStream()
    self.feed = feed
    preview = Task {
      do { return try await live(stream, profile.locale, partial) } catch {
        feed.finish()
        if !Task.isCancelled { unavailable() }
        throw error
      }
    }
  }

  package func append(_ bytes: Data) throws -> Double {
    guard !ended else { throw CancellationError() }
    let level = try clip.append(bytes)
    feed.yield(bytes)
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
    feed.finish()
    try Task.checkCancellation()
    guard clip.hasSignal else {
      preview.cancel()
      throw VoiceFailure.silence
    }
    let raw: String
    if profile.model == .apple {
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
    feed.finish()
    preview.cancel()
  }
}
