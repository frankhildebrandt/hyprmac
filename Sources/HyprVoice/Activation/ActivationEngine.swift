import Foundation

/// Runs the bundled speech engine, which ends successfully once it hears the word.
struct ActivationEngine: Sendable {
  let engine: URL
  let model: URL

  init(bundle: Bundle = .main) {
    engine = bundle.bundleURL.appending(path: "Contents/Helpers/hyprvoice-asr")
    model = bundle.bundleURL.appending(path: "Contents/Resources/ActivationWord")
  }

  @concurrent func wait(for phrase: ActivationPhrase, in audio: ActivationListener.Audio)
    async throws
  {
    let task = Process()
    let sound = Pipe()
    task.executableURL = engine
    task.arguments =
      ["listen"]
      + ["encoder.onnx", "decoder.onnx", "joiner.onnx", "tokens.txt"].map {
        model.appending(path: $0).path
      }
      + [phrase.sounds.joined(separator: "\n")]
    task.environment = [:]
    task.standardInput = sound
    task.standardOutput = FileHandle.nullDevice
    task.standardError = FileHandle.nullDevice
    let (ended, status) = AsyncStream<Int32>.makeStream()
    task.terminationHandler = {
      status.yield($0.terminationStatus)
      status.finish()
    }
    try task.run()
    defer { if task.isRunning { task.terminate() } }
    let pipe = sound.fileHandleForWriting
    guard fcntl(pipe.fileDescriptor, F_SETNOSIGPIPE, 1) == 0 else { throw VoiceFailure.recognizer }
    let feed = Task {
      defer { try? pipe.close() }
      for try await bytes in audio { try pipe.write(contentsOf: bytes) }
    }
    defer { feed.cancel() }
    var iterator = ended.makeAsyncIterator()
    guard await iterator.next() == 0 else { throw VoiceFailure.recognizer }
  }
}
