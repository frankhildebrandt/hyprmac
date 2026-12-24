import Foundation
import HyprAvatarControl
import HyprIPC
import Synchronization

/// A sentence that has been spoken. The words get their times a moment later.
private struct Take {
  let recording: Recording
  var words: [Span]?
}

/// Has the sentences spoken before the figure needs them, and keeps them. Without a key or a voice it stays silent.
package final class VoiceDesk: Sendable {
  package typealias Transport = @Sendable (URLRequest) throws -> (Data, Int)

  /// When the words of a recording in this language are spoken. It may take its time.
  package typealias Listener = @Sendable (Recording, String) throws -> [HeardWord]

  fileprivate struct Work {
    var voice: Voice?
    var keys: [VoiceService: String] = [:]
    var running: Set<Line> = []
    var ready: [Line: Take] = [:]
    var listening: Set<Line> = []
    /// The oldest sentence comes first and goes first.
    var order: [Line] = []
    /// What somebody has asked for last. It stays complete, or a long talk would ask for its sentences forever.
    var wanted: Set<Line> = []
    var failure: String?

    var key: String? { voice.flatMap { keys[$0.service] } }
  }

  /// The bytes of all recordings. Beyond that the oldest ones go that nobody wants any more.
  private let limit: Int
  private let work = Mutex(Work())
  private let queue = OperationQueue()
  /// Few at once and after everything else, so that a slower Mac still draws at full speed.
  private let ears = OperationQueue()
  private let send: Transport
  private let listen: Listener

  /// The usual limit holds about one hour and a half of speech.
  package init(
    limit: Int = 256 << 20, send: @escaping Transport, listen: @escaping Listener
  ) {
    (self.limit, self.send, self.listen) = (limit, send, listen)
    queue.maxConcurrentOperationCount = 8
    queue.qualityOfService = .userInitiated
    ears.maxConcurrentOperationCount = 2
    ears.qualityOfService = .utility
  }

  /// Another voice says everything anew. The answer tells whether it is another one.
  @discardableResult func use(_ voice: Voice?) -> Bool {
    work.withLock {
      guard $0.voice != voice else { return false }
      $0 = Work(voice: voice, keys: $0.keys)
      return true
    }
  }

  func unlock(_ keys: [VoiceService: String]) {
    work.withLock { ($0.keys, $0.failure) = (keys, nil) }
  }

  var failure: String? { work.withLock(\.failure) }
  var hasKey: Bool { work.withLock { $0.key != nil } }

  /// The length of every sentence that is ready, in seconds.
  var lengths: [Line: Double] { work.withLock { $0.ready.mapValues(\.recording.seconds) } }

  /// The times of the words in every sentence that somebody has listened to.
  var words: [Line: [Span]] { work.withLock { $0.ready.compactMapValues(\.words) } }

  /// The whole text, or nothing as long as one of its sentences is missing.
  func sound(of text: String) -> Recording? {
    let ready = work.withLock(\.ready)
    let sentences = Line.all(in: text)
    let list = sentences.compactMap { ready[$0]?.recording }
    return list.count == sentences.count ? .joined(list, pause: Speech.pause) : nil
  }

  /// Whether the times of some words are still on their way.
  func isListening(to texts: [String]) -> Bool {
    let sentences = texts.flatMap(Line.all)
    return work.withLock { !$0.listening.isDisjoint(with: sentences) }
  }

  /// Whether some sentences are not spoken yet, no matter why. Without a key or a voice nobody waits for them.
  func lacks(_ texts: [String]) -> Bool {
    let sentences = texts.flatMap(Line.all)
    return work.withLock { work in
      work.key != nil && sentences.contains { work.ready[$0] == nil }
    }
  }

  /// Ask for all sentences that are missing, without waiting for them.
  func fetch(_ texts: [String]) {
    let sentences = texts.flatMap(Line.all)
    work.withLock { work in
      guard let voice = work.voice, let key = work.key else { return }
      if !sentences.isEmpty { work.wanted = Set(sentences) }
      let missing = sentences.filter { work.ready[$0] == nil && work.running.insert($0).inserted }
      if !missing.isEmpty { work.failure = nil }
      for sentence in missing {
        queue.addOperation { [self] in speak(sentence, voice, key) }
      }
    }
  }

  /// Wait a moment for the sentences. A client gives up after five seconds, so more work asks for another try.
  /// After a failure the figure speaks without sound. The times of the words are not worth a long wait.
  func prepare(_ texts: [String], patience: Duration) throws {
    fetch(texts)
    let sentences = Set(texts.flatMap(Line.all))
    let deadline = ContinuousClock.now + patience
    while work.withLock({ !$0.running.isDisjoint(with: sentences) }) {
      guard ContinuousClock.now < deadline else {
        throw CommandError(
          "HyprAvatar is still preparing the voice. Send the same command again in a few seconds.")
      }
      Thread.sleep(forTimeInterval: 0.02)
    }
    let enough = min(deadline, ContinuousClock.now + .milliseconds(500))
    while ContinuousClock.now < enough,
      work.withLock({ !$0.listening.isDisjoint(with: sentences) })
    {
      Thread.sleep(forTimeInterval: 0.02)
    }
  }

  /// One failure is enough. The other sentences would fail for the same reason.
  private func speak(_ sentence: Line, _ voice: Voice, _ key: String) {
    guard work.withLock({ $0.failure == nil && $0.voice == voice }) else {
      return finish(sentence, voice, nil)
    }
    finish(
      sentence, voice,
      Result {
        let (body, status) = try send(voice.request(for: sentence, key: key))
        return try voice.service.recording(from: body, status: status)
      })
  }

  private func finish(
    _ sentence: Line, _ voice: Voice, _ result: Result<Recording, any Error>?
  ) {
    work.withLock {
      guard $0.voice == voice else { return }
      $0.running.remove(sentence)
      switch result {
      case .success(let recording):
        $0.keep(sentence, recording, limit: limit)
        $0.listening.insert(sentence)
        ears.addOperation { [self] in time(sentence, recording, voice) }
      case .failure(let error): $0.failure = error.localizedDescription
      case nil: break
      }
    }
  }

  /// Without the times the subtitles stay an estimate.
  private func time(_ sentence: Line, _ recording: Recording, _ voice: Voice) {
    let heard = (try? listen(recording, voice.language)) ?? []
    let words = WordTimes.of(sentence.text, heard: heard, pauses: recording.pauses)
    work.withLock {
      guard $0.voice == voice else { return }
      $0.listening.remove(sentence)
      $0.ready[sentence]?.words = words
    }
  }
}

extension VoiceDesk.Work {
  fileprivate mutating func keep(_ sentence: Line, _ recording: Recording, limit: Int) {
    ready[sentence] = Take(recording: recording)
    order.append(sentence)
    while ready.values.reduce(0, { $0 + $1.recording.samples.count }) > limit,
      let oldest = order.firstIndex(where: { !wanted.contains($0) })
    {
      ready[order.remove(at: oldest)] = nil
    }
  }
}
