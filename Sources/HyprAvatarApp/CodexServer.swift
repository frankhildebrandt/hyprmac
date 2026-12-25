import Foundation
import HyprIPC
import Synchronization

/// The running program. Every line is one message, and the answers may come in another order than the questions.
final class CodexServer: Sendable {
  private struct State {
    var serial = 0
    var questions: [Int: Question] = [:]
    var hasQuit = false
  }

  private let process = Process()
  private let input = Pipe()
  private let patience: Double
  private let state = Mutex(State())

  init(program: String, arguments: [String], patience: Double) throws {
    self.patience = patience
    let output = Pipe()
    process.executableURL = URL(filePath: program)
    process.arguments = arguments
    process.standardInput = input
    process.standardOutput = output
    process.standardError = FileHandle.nullDevice
    /// Writing to a program that has quit must be an error and not the end of the app.
    _ = fcntl(input.fileHandleForWriting.fileDescriptor, F_SETNOSIGPIPE, 1)
    try process.run()
    let lines = output.fileHandleForReading
    Thread.detachNewThread { [weak self] in
      var rest = Data()
      while case let data = lines.availableData, !data.isEmpty {
        rest += data
        while let end = rest.firstIndex(of: 10) {
          self?.hear(rest[..<end])
          rest = Data(rest[rest.index(after: end)...])
        }
      }
      self?.quit()
    }
  }

  deinit { process.terminate() }

  var isRunning: Bool { state.withLock { !$0.hasQuit } }

  func tell(_ message: Message) throws {
    let line = Data((try Wire.encode(message) + "\n").utf8)
    /// Two messages at once must not mix.
    try state.withLock { _ in try input.fileHandleForWriting.write(contentsOf: line) }
  }

  func ask(_ method: String, _ params: Message) throws -> Message {
    let question = Question()
    let id = try state.withLock { state in
      guard !state.hasQuit else { throw Self.gone }
      state.serial += 1
      state.questions[state.serial] = question
      return state.serial
    }
    defer { state.withLock { $0.questions[id] = nil } }
    do { try tell(["id": id, "method": method, "params": params]) } catch { throw Self.gone }
    guard let line = try question.wait(patience) else { throw Self.gone }
    let answer = try Wire.decode(line)
    if let error = answer["error"] as? Message {
      throw CommandError("Codex: \(String((error["message"] as? String ?? "Error").prefix(300)))")
    }
    return answer["result"] as? Message ?? [:]
  }

  /// Requests of Codex itself, such as for a permission, are declined. Nobody could answer them.
  private func hear(_ data: Data) {
    let line = String(decoding: data, as: UTF8.self)
    guard let message = try? Wire.decode(line), let id = message["id"] else { return }
    if message["method"] != nil {
      try? tell(["id": id, "error": ["code": -32601, "message": "Not supported"]])
    } else if let id = id as? Int {
      state.withLock { $0.questions[id] }?.answer(line)
    }
  }

  private func quit() {
    let open = state.withLock { state in
      state.hasQuit = true
      return state.questions.values
    }
    for question in open { question.answer(nil) }
  }

  private static let gone = CommandError("Codex has quit. Check whether codex login works.")
}

/// Holds up its thread until the answer is there.
private final class Question: Sendable {
  private let line = Mutex<String?>(nil)
  private let arrived = DispatchSemaphore(value: 0)

  func answer(_ line: String?) {
    self.line.withLock { $0 = line }
    arrived.signal()
  }

  /// Nothing if the program has quit.
  func wait(_ patience: Double) throws -> String? {
    guard arrived.wait(timeout: .now() + patience) == .success else {
      throw CommandError("Codex did not answer in time")
    }
    return line.withLock(\.self)
  }
}
