import Foundation

/// Waits for the activation word while no dictation needs the microphone.
@MainActor package final class ActivationListener {
  package typealias Audio = AsyncThrowingStream<Data, any Error>
  /// Returns as soon as the word was heard.
  package typealias Spot = @Sendable (ActivationPhrase, Audio) async throws -> Void

  package var capture: () throws -> (Audio, () -> Void) = { throw VoiceFailure.microphone }
  package var spot: Spot = { _, _ in throw VoiceFailure.recognizer }
  package var heard: () -> Void = {}
  package var retry: Duration = .seconds(5)
  private var task: Task<Void, Never>?
  private var stop: (() -> Void)?
  private var phrase: ActivationPhrase?

  package init() {}

  /// No phrase means nobody may listen right now.
  package func update(_ phrase: ActivationPhrase?) {
    if phrase != self.phrase { end() }
    self.phrase = phrase
    guard let phrase, task == nil else { return }
    task = Task { [weak self] in
      while !Task.isCancelled, let self {
        if await self.listen(for: phrase) { return }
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
  private func listen(for phrase: ActivationPhrase) async -> Bool {
    do {
      let (audio, stop) = try capture()
      self.stop = stop
      try await spot(phrase, audio)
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
