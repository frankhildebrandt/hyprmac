import Foundation
import HyprAvatarControl
import HyprIPC
import Synchronization

/// Orders the sentences of the stage or of one film before the figure needs them. Without a key or a voice it stays
/// silent. What nobody else needs may go with the desk.
final class VoiceDesk: Sendable {
  typealias Transport = @Sendable (URLRequest) throws -> (Data, Int)

  /// When the words of a recording in this language are spoken. It may take its time.
  typealias Listener = @Sendable (Recording, String) throws -> [HeardWord]

  private let id = UUID()
  private let booth: VoiceBooth
  /// A film with many sentences does not hold up the stage.
  private let queue = OperationQueue()

  /// The usual limit holds about one hour and a half of speech.
  convenience init(
    limit: Int = 256 << 20, send: @escaping Transport, sound: @escaping SoundTool,
    listen: @escaping Listener
  ) {
    self.init(VoiceBooth(limit: limit, send: send, sound: sound, listen: listen), VoiceOrder())
  }

  private init(_ booth: VoiceBooth, _ order: VoiceOrder) {
    self.booth = booth
    queue.maxConcurrentOperationCount = 8
    queue.qualityOfService = .userInitiated
    booth.work.withLock { $0.orders[id] = order }
  }

  deinit {
    booth.work.withLock {
      $0.orders[id] = nil
      $0.tidy()
    }
  }

  /// The voice for the film of a talk. Another voice on the stage does not change it.
  func forFilm(_ talk: [String]) -> VoiceDesk {
    let voice = booth.work.withLock { $0.orders[id]?.voice }
    return VoiceDesk(booth, VoiceOrder(voice, talk: talk))
  }

  /// Nobody needs the sentences any more that are still waiting for their turn.
  func stop() { booth.work.withLock { $0.orders[id]?.waiting = [] } }

  /// Follow the voice and the open talk of the stage. The answer tells whether it is another voice.
  @discardableResult func use(_ voice: Voice?, for talk: [String] = []) -> Bool {
    booth.work.withLock {
      let isOther = $0.orders[id]?.voice != voice
      if isOther { $0.orders[id]?.use(voice) }
      $0.orders[id]?.open(talk)
      $0.tidy()
      return isOther
    }
  }

  func unlock(_ keys: [VoiceService: VoiceKey]) {
    booth.work.withLock {
      $0.keys = keys
      $0.orders[id]?.failure = nil
    }
  }

  /// Why the last sentence failed, or why there is no key for one.
  var failure: String? {
    booth.work.withLock {
      if case .unreadable(let reason)? = $0.entry(for: $0.orders[id]?.voice) { return reason }
      return $0.orders[id]?.failure
    }
  }

  /// Nobody has entered a key yet.
  var lacksKey: Bool { entry == nil }
  var hasKey: Bool { if case .known? = entry { true } else { false } }
  /// Whether macOS still asks if the app may read the key.
  var awaitsKey: Bool { entry == .requested }
  private var entry: VoiceKey? { booth.work.withLock { $0.entry(for: $0.orders[id]?.voice) } }

  /// The length of every sentence that is ready, in seconds.
  var lengths: [Line: Double] { ready.mapValues(\.recording.seconds) }

  /// The times of the words in every sentence that somebody has listened to.
  var words: [Line: [Span]] { ready.compactMapValues(\.words) }

  private var ready: [Line: Take] {
    booth.work.withLock { work in
      let voice = work.orders[id]?.voice
      return Dictionary(
        uniqueKeysWithValues: work.ready.lazy.filter { $0.key.voice == voice }
          .map { ($0.key.line, $0.value) })
    }
  }

  /// The whole text, or nothing as long as one of its sentences is missing.
  func sound(of text: String) -> Recording? {
    let sentences = Line.all(in: text)
    let list = booth.work.withLock { work in
      let voice = work.orders[id]?.voice
      return sentences.compactMap { line in
        voice.flatMap { work.ready[Part(voice: $0, line: line)]?.recording }
      }
    }
    return list.count == sentences.count ? .joined(list, pause: Speech.pause) : nil
  }

  /// Whether the times of some words are still on their way.
  func isListening(to texts: [String]) -> Bool { has(texts) { $0.listening.contains($1) } }

  /// Whether some sentences are not spoken yet, no matter why.
  func lacks(_ texts: [String]) -> Bool { has(texts) { $0.ready[$1] == nil } }

  /// Whether this is true for one of the sentences. Without a voice there are none.
  private func has(_ texts: [String], _ matches: (VoiceWork, Part) -> Bool) -> Bool {
    let lines = texts.flatMap(Line.all)
    return booth.work.withLock { work in
      guard let voice = work.orders[id]?.voice else { return false }
      return lines.contains { matches(work, Part(voice: voice, line: $0)) }
    }
  }

  /// Ask for all sentences and times of words that are missing, without waiting for them.
  func fetch(_ texts: [String]) {
    let lines = texts.flatMap(Line.all)
    let (missing, unheard) = booth.work.withLock { $0.ask(for: lines, by: id) }
    for part in missing { queue.addOperation { [booth] in booth.speak(part) } }
    unheard.forEach(booth.hear)
  }

  /// Wait a moment for the sentences. A client gives up after five seconds, so more work asks for another try.
  /// After a failure the figure speaks without sound. The times of the words are not worth a long wait.
  func prepare(_ texts: [String], patience: Duration) throws {
    fetch(texts)
    let lines = Set(texts.flatMap(Line.all))
    let deadline = ContinuousClock.now + patience
    while booth.work.withLock({ $0.orders[id]?.waiting.isDisjoint(with: lines) == false }) {
      guard ContinuousClock.now < deadline else {
        throw CommandError(
          "HyprAvatar is still preparing the voice. Send the same command again in a few seconds.")
      }
      Thread.sleep(forTimeInterval: 0.02)
    }
    let enough = min(deadline, ContinuousClock.now + .milliseconds(500))
    while ContinuousClock.now < enough, isListening(to: texts) {
      Thread.sleep(forTimeInterval: 0.02)
    }
  }
}
