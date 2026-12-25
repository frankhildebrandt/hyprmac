import Foundation

/// Waits for the activation word while no dictation needs the microphone.
@MainActor package final class ActivationListener {
  package typealias Audio = AsyncThrowingStream<Data, any Error>
  /// Returns as soon as the word was heard.
  package typealias Spot = @Sendable (Audio) async throws -> Void

  package var capture: () throws -> (Audio, () -> Void) = { throw VoiceFailure.microphone }
  package var spot: Spot = { _ in throw VoiceFailure.recognizer }
  package var heard: () -> Void = {}
  package var retry: Duration = .seconds(5)
  private var task: Task<Void, Never>?
  private var stop: (() -> Void)?

  package init() {}

  package func update(active: Bool) {
    guard active else { return end() }
    guard task == nil else { return }
    task = Task { [weak self] in
      while !Task.isCancelled, let self {
        if await self.listen() { return }
        try? await Task.sleep(for: self.retry)
      }
    }
  }

  private func end() {
    task?.cancel()
    task = nil
    close()
  }

  private func close() {
    stop?()
    stop = nil
  }

  /// A dictation opens the microphone itself, so release it before reporting the word.
  private func listen() async -> Bool {
    do {
      let (audio, stop) = try capture()
      self.stop = stop
      try await spot(audio)
    } catch {
      if !Task.isCancelled { close() }
      return false
    }
    guard !Task.isCancelled else { return true }
    close()
    task = nil
    heard()
    return true
  }
}
