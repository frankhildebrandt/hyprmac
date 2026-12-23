import Foundation
import HyprAvatarControl
import HyprIPC
import Synchronization

/// Has the sentences spoken before the figure needs them, and keeps them. Without a key or a voice it stays silent.
package final class VoiceDesk: Sendable {
  package typealias Transport = @Sendable (URLRequest) throws -> (Data, Int)

  fileprivate struct Work {
    var voice: GoogleVoice?
    var key: String?
    var running: Set<String> = []
    var ready: [String: Recording] = [:]
    /// The oldest sentence comes first and goes first.
    var order: [String] = []
    var failure: String?
  }

  /// About one hour and a half of speech.
  fileprivate static let limit = 256 << 20
  private let work = Mutex(Work())
  private let queue = OperationQueue()
  private let send: Transport

  package init(send: @escaping Transport) {
    self.send = send
    queue.maxConcurrentOperationCount = 8
    queue.qualityOfService = .userInitiated
  }

  /// Another voice says everything anew.
  func use(_ voice: GoogleVoice?) {
    work.withLock {
      guard $0.voice != voice else { return }
      $0 = Work(voice: voice, key: $0.key)
    }
  }

  func unlock(_ key: String?) { work.withLock { ($0.key, $0.failure) = (key, nil) } }

  var failure: String? { work.withLock(\.failure) }
  var hasKey: Bool { work.withLock { $0.key != nil } }

  /// The length of every sentence that is ready, in seconds.
  var lengths: [String: Double] { work.withLock { $0.ready.mapValues(\.seconds) } }

  /// The whole text, or nothing as long as one of its sentences is missing.
  func sound(of text: String) -> Recording? {
    let ready = work.withLock(\.ready)
    let sentences = Speech.sentences(text)
    let list = sentences.compactMap { ready[$0] }
    return list.count == sentences.count ? .joined(list, pause: Speech.pause) : nil
  }

  /// Ask for all sentences that are missing, without waiting for them.
  func fetch(_ texts: [String]) {
    let sentences = texts.flatMap(Speech.sentences)
    work.withLock { work in
      guard let voice = work.voice, let key = work.key else { return }
      let missing = sentences.filter { work.ready[$0] == nil && work.running.insert($0).inserted }
      if !missing.isEmpty { work.failure = nil }
      for sentence in missing {
        queue.addOperation { [self] in speak(sentence, voice, key) }
      }
    }
  }

  /// Wait a moment for the sentences. A client gives up after five seconds, so more work asks for another try.
  /// After a failure the figure speaks without sound.
  func prepare(_ texts: [String], patience: Duration) throws {
    fetch(texts)
    let sentences = Set(texts.flatMap(Speech.sentences))
    let deadline = ContinuousClock.now + patience
    while work.withLock({ !$0.running.isDisjoint(with: sentences) }) {
      guard ContinuousClock.now < deadline else {
        throw CommandError(
          "HyprAvatar is still preparing the voice. Send the same command again in a few seconds.")
      }
      Thread.sleep(forTimeInterval: 0.02)
    }
  }

  /// One failure is enough. The other sentences would fail for the same reason.
  private func speak(_ sentence: String, _ voice: GoogleVoice, _ key: String) {
    guard work.withLock({ $0.failure == nil && $0.voice == voice }) else {
      return finish(sentence, voice, nil)
    }
    finish(
      sentence, voice,
      Result {
        let (body, status) = try send(voice.request(for: sentence, key: key))
        return try GoogleVoice.recording(from: body, status: status)
      })
  }

  private func finish(
    _ sentence: String, _ voice: GoogleVoice, _ result: Result<Recording, any Error>?
  ) {
    work.withLock {
      guard $0.voice == voice else { return }
      $0.running.remove(sentence)
      switch result {
      case .success(let recording): $0.keep(sentence, recording)
      case .failure(let error): $0.failure = error.localizedDescription
      case nil: break
      }
    }
  }
}

extension VoiceDesk.Work {
  fileprivate mutating func keep(_ sentence: String, _ recording: Recording) {
    ready[sentence] = recording
    order.append(sentence)
    while ready.values.reduce(0, { $0 + $1.samples.count }) > VoiceDesk.limit, order.count > 1 {
      ready[order.removeFirst()] = nil
    }
  }
}
