import HyprAvatarControl

/// Whether some voices can speak at the moment.
struct VoiceOutlook {
  private let keys: [(voice: Voice, key: VoiceKey?)]
  private let failures: [String]

  init(_ voices: Set<Voice>, _ work: VoiceWork, _ order: VoiceOrder?) {
    keys = voices.map { ($0, work.entry(for: $0)) }
    failures = keys.compactMap { voice, key in
      if case .unreadable(let reason)? = key { reason } else { order?.failures[voice] }
    }
  }

  /// Why the last sentence failed, or why there is no key for one.
  var failure: String? { failures.first }

  /// A voice for which nobody has entered a key yet.
  var withoutKey: Voice? { keys.first { $0.key == nil }?.voice }

  var hasKey: Bool { keys.contains { if case .known? = $0.key { true } else { false } } }

  /// Whether macOS still asks if the app may read a key.
  var awaitsKey: Bool { keys.contains { $0.key == .requested } }
}
