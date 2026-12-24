import Foundation
import HyprAvatarControl

/// A sentence that has been spoken. The words get their times a moment later.
struct Take {
  let recording: Recording
  var words: [Span]?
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
  /// What the service is speaking right now.
  private var running: Set<Part> = []
  private(set) var ready: [Part: Take] = [:]
  /// Recordings whose words are still looked for. They stay until then.
  private(set) var listening: Set<Part> = []
  /// The oldest recording comes first and goes first.
  private var byAge: [Part] = []

  init(limit: Int) { self.limit = limit }

  /// The sentences that nobody has asked for yet on behalf of this order.
  mutating func ask(for lines: [Line], by id: UUID) -> [Part] {
    orders[id]?.ask(for: Set(lines))
    guard let voice = orders[id]?.voice, key(for: voice) != nil else { return [] }
    let missing = lines.map { Part(voice: voice, line: $0) }.filter {
      ready[$0] == nil && orders[id]?.waiting.insert($0.line).inserted == true
    }
    if !missing.isEmpty { orders[id]?.failure = nil }
    return missing
  }

  /// The key if this order still needs the sentence and nobody else has already sent it. One failure is enough,
  /// because the other sentences would fail for the same reason.
  mutating func begin(_ part: Part, for id: UUID) -> String? {
    guard let order = orders[id], order.voice == part.voice, order.waiting.contains(part.line)
    else { return nil }
    guard order.failure == nil, let key = key(for: part.voice) else {
      orders[id]?.waiting.remove(part.line)
      return nil
    }
    return running.insert(part).inserted ? key : nil
  }

  /// Everybody who waits for the sentence gets the answer.
  mutating func end(_ part: Part, _ result: Result<Recording, any Error>) {
    running.remove(part)
    var failure: String?
    switch result {
    case .success(let recording):
      ready[part] = Take(recording: recording)
      byAge.append(part)
      listening.insert(part)
    case .failure(let error): failure = error.localizedDescription
    }
    for (id, order) in orders where order.voice == part.voice && order.waiting.contains(part.line) {
      orders[id]?.waiting.remove(part.line)
      orders[id]?.failure = failure ?? order.failure
    }
    tidy()
  }

  mutating func hear(_ words: [Span]?, in part: Part) {
    listening.remove(part)
    ready[part]?.words = words
    tidy()
  }

  mutating func tidy() {
    var excess = ready.values.reduce(-limit) { $0 + $1.recording.samples.count }
    guard excess > 0 else { return }
    for part in byAge where excess > 0 && !isNeeded(part) {
      excess -= ready.removeValue(forKey: part)?.recording.samples.count ?? 0
    }
    byAge = byAge.filter { ready[$0] != nil }
  }

  private func isNeeded(_ part: Part) -> Bool {
    listening.contains(part)
      || orders.values.contains { $0.voice == part.voice && $0.needs(part.line) }
  }

  func entry(for voice: Voice?) -> VoiceKey? { voice.flatMap { keys[$0.service] } }

  func key(for voice: Voice?) -> String? {
    if case .known(let key)? = entry(for: voice) { key } else { nil }
  }
}
