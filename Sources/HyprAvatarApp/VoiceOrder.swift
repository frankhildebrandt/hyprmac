import HyprAvatarControl

/// What the stage or a film wants to have spoken.
struct VoiceOrder {
  var cast: VoiceCast
  /// Asked for, but neither there nor given up.
  var waiting: Set<Part> = []
  /// Why the last sentence of a voice failed.
  var failures: [Voice: String] = [:]
  private var talk: [Passage]
  private var talkParts: Set<Part>
  /// The last few requests. A client repeats one that takes long, and others may come in between.
  private var recent: [Set<Part>] = []

  init(_ cast: VoiceCast, talk: [Passage] = []) {
    (self.cast, self.talk, talkParts) = (cast, talk, Set(cast.parts(of: talk)))
  }

  /// The talk may ask for each of its sentences until it closes. Other voices say everything anew.
  mutating func use(_ cast: VoiceCast, for talk: [Passage]) {
    guard cast.all == self.cast.all else {
      self = VoiceOrder(cast, talk: talk)
      return
    }
    guard cast != self.cast || talk != self.talk else { return }
    (self.cast, self.talk, talkParts) = (cast, talk, Set(cast.parts(of: talk)))
    recent.removeAll { $0.isSubset(of: talkParts) }
  }

  /// A request of the open talk ends with it.
  mutating func ask(for parts: Set<Part>) {
    guard !parts.isSubset(of: talkParts) else { return }
    recent.removeAll { $0 == parts }
    recent = recent.suffix(3) + [parts]
  }

  func needs(_ part: Part) -> Bool {
    talkParts.contains(part) || recent.contains { $0.contains(part) }
  }
}
