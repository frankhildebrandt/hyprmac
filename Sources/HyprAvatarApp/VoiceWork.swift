import Foundation
import HyprAvatarControl

/// A sentence that has been spoken. The words get their times a moment later.
struct Take {
  let recording: Recording
  var words: [Span]?
  var isHeard = false
}

/// A sentence in one voice.
struct Part: Hashable {
  let voice: Voice
  let line: Line
}

/// All recordings and all requests of the app. Every sentence exists only once, because each one costs money.
struct VoiceWork {
  /// The bytes of all recordings. Beyond that the oldest ones go that nobody needs any more.
  let limit: Int
  var keys: [VoiceService: VoiceKey] = [:]
  /// What the stage and the films want.
  var orders: [UUID: VoiceOrder] = [:]
  /// What the service is speaking right now, and the key for it.
  private var running: [Part: String] = [:]
  private(set) var ready: [Part: Take] = [:]
  /// Recordings whose words are still looked for.
  private(set) var listening: Set<Part> = []
  /// The oldest recording comes first and goes first.
  private var byAge: [Part] = []

  init(limit: Int) { self.limit = limit }

  /// The sentences that somebody has to speak for this order, and the ones that somebody has to listen to.
  mutating func ask(for parts: [Part], by id: UUID) -> (missing: [Part], unheard: [Part]) {
    orders[id]?.ask(for: Set(parts))
    let unheard = parts.filter { ready[$0]?.isHeard == false && listening.insert($0).inserted }
    let missing = parts.filter {
      key(for: $0.voice) != nil && ready[$0] == nil
        && orders[id]?.waiting.insert($0).inserted == true
    }
    for part in missing { orders[id]?.failures[part.voice] = nil }
    return (missing, unheard)
  }

  /// The key if somebody still waits for the sentence and it is not on its way. One failure is enough, because the
  /// other sentences of the voice would fail for the same reason.
  mutating func begin(_ part: Part) -> String? {
    guard running[part] == nil else { return nil }
    let key = key(for: part.voice)
    for (id, order) in orders where key == nil || order.failures[part.voice] != nil {
      orders[id]?.waiting.remove(part)
    }
    guard let key, orders.values.contains(where: { $0.waiting.contains(part) }) else { return nil }
    running[part] = key
    return key
  }

  /// Everybody who waits for the sentence gets the answer. The failure of a key that has changed since then counts
  /// for nobody, so the sentence needs another try.
  mutating func end(_ part: Part, _ result: Result<Recording, any Error>) -> Bool {
    let used = running.removeValue(forKey: part)
    if case .failure = result, used != key(for: part.voice) { return false }
    var failure: String?
    switch result {
    case .success(let recording):
      ready[part] = Take(recording: recording)
      byAge.append(part)
      listening.insert(part)
    case .failure(let error): failure = error.localizedDescription
    }
    for (id, order) in orders where order.waiting.contains(part) {
      orders[id]?.waiting.remove(part)
      orders[id]?.failures[part.voice] = failure ?? order.failures[part.voice]
    }
    tidy()
    return true
  }

  /// The recording if its words are still of use. Otherwise the next request asks for them again.
  mutating func listen(to part: Part) -> Recording? {
    guard listening.contains(part), isNeeded(part) else {
      listening.remove(part)
      return nil
    }
    return ready[part]?.recording
  }

  /// The recording may have gone in the meantime, and another one may have come.
  mutating func hear(_ words: [Span]?, in recording: Recording, of part: Part) {
    guard ready[part]?.recording == recording else { return }
    ready[part] = Take(recording: recording, words: words, isHeard: true)
    listening.remove(part)
  }

  mutating func tidy() {
    var excess = ready.values.reduce(-limit) { $0 + $1.recording.samples.count }
    guard excess > 0 else { return }
    for part in byAge where excess > 0 && !isNeeded(part) {
      excess -= ready.removeValue(forKey: part)?.recording.samples.count ?? 0
      listening.remove(part)
    }
    byAge = byAge.filter { ready[$0] != nil }
  }

  private func isNeeded(_ part: Part) -> Bool {
    orders.values.contains { $0.needs(part) }
  }

  /// A voice without a service of its own needs no key.
  func entry(for voice: Voice) -> VoiceKey? {
    guard let service = voice.service else { return .known("") }
    return keys[service]
  }

  func key(for voice: Voice) -> String? {
    if case .known(let key)? = entry(for: voice) { key } else { nil }
  }
}
