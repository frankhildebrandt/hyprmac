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
    self.init(
      VoiceBooth(limit: limit, send: send, sound: sound, listen: listen),
      VoiceOrder(VoiceCast(StageSource.axo.addon, voices: [:])))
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

  /// The voices for the film of a talk. Another voice on the stage does not change them.
  func forFilm(_ cast: VoiceCast, _ talk: [Passage]) -> VoiceDesk {
    VoiceDesk(booth, VoiceOrder(cast, talk: talk))
  }

  /// Nobody needs the sentences any more that are still waiting for their turn.
  func stop() { booth.work.withLock { $0.orders[id]?.waiting = [] } }

  /// Follow the figures and the open talk of the stage. The answer tells whether somebody else speaks or in another way.
  @discardableResult func use(_ cast: VoiceCast, for talk: [Passage] = []) -> Bool {
    booth.work.withLock {
      let isOther = $0.orders[id]?.cast != cast
      $0.orders[id]?.use(cast, for: talk)
      $0.tidy()
      return isOther
    }
  }

  /// The next slide belongs to this figure.
  func speak(as figure: String) { booth.work.withLock { $0.orders[id]?.cast.figure = figure } }

  func unlock(_ keys: [VoiceService: VoiceKey]) {
    booth.work.withLock {
      $0.keys = keys
      $0.orders[id]?.failures = [:]
    }
  }

  /// Ask ElevenLabs for the voices in the account of the user.
  func elevenVoices() throws -> [OwnVoice] { try booth.elevenVoices() }

  /// Whether a figure can speak, usually the one on the stage.
  func outlook(of figure: String? = nil) -> VoiceOutlook {
    outlook { [$0.voice(of: figure ?? $0.figure)] }
  }

  /// Whether the figures can say all of these texts.
  func outlook(for texts: [Passage]) -> VoiceOutlook {
    outlook { cast in texts.map(cast.voice(for:)) }
  }

  private func outlook(_ choose: (VoiceCast) -> [Voice?]) -> VoiceOutlook {
    booth.work.withLock { work in
      let order = work.orders[id]
      let voices = order.map { choose($0.cast) } ?? []
      return VoiceOutlook(Set(voices.compactMap(\.self)), work, order)
    }
  }

  /// The length of every sentence that the figure on the stage can say, in seconds.
  var lengths: [Line: Double] { ready.mapValues(\.recording.seconds) }

  /// The times of the words in every sentence that somebody has listened to.
  var words: [Line: [Span]] { ready.compactMapValues(\.words) }

  private var ready: [Line: Take] {
    booth.work.withLock { work in
      let voice = work.orders[id]?.cast.voice
      return Dictionary(
        uniqueKeysWithValues: work.ready.lazy.filter { $0.key.voice == voice }
          .map { ($0.key.line, $0.value) })
    }
  }

  /// The lengths for a whole talk with all its figures. If two of them say the same, the one on the stage counts.
  var talkLengths: [Line: Double] {
    let all = booth.work.withLock { work in
      let voices = work.orders[id]?.cast.all ?? []
      return work.ready.filter { voices.contains($0.key.voice) }
        .map { ($0.key.line, $0.value.recording.seconds) }
    }
    return lengths.merging(all) { own, _ in own }
  }

  /// The whole text, or nothing as long as one of its sentences is missing.
  func sound(of text: String) -> Recording? {
    let sentences = Line.all(in: text)
    let list = booth.work.withLock { work in
      let voice = work.orders[id]?.cast.voice
      return sentences.compactMap { line in
        voice.flatMap { work.ready[Part(voice: $0, line: line)]?.recording }
      }
    }
    return list.count == sentences.count ? .joined(list, pause: Speech.pause) : nil
  }

  /// Whether the times of some words are still on their way.
  func isListening(to texts: [Passage]) -> Bool { has(texts) { $0.listening.contains($1) } }

  /// Whether some sentences are not spoken yet, no matter why.
  func lacks(_ texts: [Passage]) -> Bool { has(texts) { $0.ready[$1] == nil } }

  /// Whether this is true for one of the sentences. A figure without a voice has none.
  private func has(_ texts: [Passage], _ matches: (VoiceWork, Part) -> Bool) -> Bool {
    booth.work.withLock { work in
      work.orders[id]?.cast.parts(of: texts).contains { matches(work, $0) } ?? false
    }
  }

  /// Ask for all sentences and times of words that are missing, without waiting for them.
  @discardableResult func fetch(_ texts: [Passage]) -> Set<Part> {
    let (parts, missing, unheard) = booth.work.withLock { work in
      let parts = work.orders[id]?.cast.parts(of: texts) ?? []
      let (missing, unheard) = work.ask(for: parts, by: id)
      return (parts, missing, unheard)
    }
    for part in missing { queue.addOperation { [booth] in booth.speak(part) } }
    unheard.forEach(booth.hear)
    return Set(parts)
  }

  /// Wait a moment for the sentences. A client gives up after five seconds, so more work asks for another try.
  /// After a failure the figure speaks without sound. The times of the words are not worth a long wait.
  func prepare(_ texts: [Passage], patience: Duration) throws {
    let parts = fetch(texts)
    let deadline = ContinuousClock.now + patience
    while booth.work.withLock({ $0.orders[id]?.waiting.isDisjoint(with: parts) == false }) {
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
