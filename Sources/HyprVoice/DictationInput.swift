import Foundation

/// A hold owns one recognition stream. Only the microphone is replaced on a capture failure.
@MainActor final class DictationInput {
  typealias Audio = AsyncThrowingStream<Data, any Error>
  typealias Open = () throws -> (Audio, () -> Void)

  private let open: Open
  private var audio: Audio
  private var stopCapture: (() -> Void)?
  private var waiting: Task<Void, any Error>?
  private var released = false

  init(open: @escaping Open) throws {
    self.open = open
    (audio, stopCapture) = try open()
  }

  func stop() {
    released = true
    waiting?.cancel()
    close()
  }

  private func close() {
    stopCapture?()
    stopCapture = nil
  }

  /// A release during recovery must not reopen the input or submit a truncated dictation.
  func collect(into take: SpeechTake, level: (Double) -> Void) async throws {
    var attempts = 1
    while true {
      do {
        for try await bytes in audio {
          try Task.checkCancellation()
          level(try take.append(bytes))
        }
        if released { return }
        throw VoiceFailure.microphone
      } catch let failure as VoiceFailure where failure == .microphone || failure == .invalidAudio {
        close()
        take.inputInterrupted()
        level(0)
        guard !released else { return }
        guard attempts < 3 else { throw failure }
        let delay = Task { [attempts] in try await Task.sleep(for: .milliseconds(100 * attempts)) }
        waiting = delay
        try? await delay.value
        waiting = nil
        guard !released, !Task.isCancelled else { return }
        attempts += 1
        (audio, stopCapture) = try open()
      }
    }
  }
}
