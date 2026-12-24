import HyprAvatarControl

/// A sentence that has been spoken. The words get their times a moment later.
struct Take {
  let recording: Recording
  var words: [Span]?
}

/// All sentences of one voice, and what is still on its way.
struct VoiceWork {
  var voice: Voice?
  var keys: [VoiceService: VoiceKey] = [:]
  var running: Set<Line> = []
  var ready: [Line: Take] = [:]
  var listening: Set<Line> = []
  /// The oldest sentence comes first and goes first.
  var order: [Line] = []
  /// What somebody has asked for last. It stays complete, or a long talk would ask for its sentences forever.
  var wanted: Set<Line> = []
  var failure: String?

  var entry: VoiceKey? { voice.flatMap { keys[$0.service] } }
  var key: String? { if case .known(let key)? = entry { key } else { nil } }

  mutating func keep(_ sentence: Line, _ take: Take, limit: Int) {
    if ready.updateValue(take, forKey: sentence) == nil { order.append(sentence) }
    while ready.values.reduce(0, { $0 + $1.recording.samples.count }) > limit,
      let oldest = order.firstIndex(where: { !wanted.contains($0) })
    {
      ready[order.remove(at: oldest)] = nil
    }
  }
}
