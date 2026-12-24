import HyprAvatarControl

/// What the stage or a film wants to have spoken.
struct VoiceOrder {
  private(set) var voice: Voice?
  /// Asked for, but neither there nor given up.
  var waiting: Set<Line> = []
  /// Why the last sentence failed.
  var failure: String?
  private var talk: [String] = []
  private var talkLines: Set<Line> = []
  /// The last few requests. A client repeats one that takes long, and others may come in between.
  private var recent: [Set<Line>] = []

  init(_ voice: Voice? = nil, talk: [String] = []) {
    self.voice = voice
    open(talk)
  }

  /// Another voice says everything anew. Only the open talk stays the same.
  mutating func use(_ voice: Voice?) { self = VoiceOrder(voice, talk: talk) }

  /// The talk may ask for each of its sentences until it closes.
  mutating func open(_ talk: [String]) {
    guard talk != self.talk else { return }
    (self.talk, talkLines) = (talk, Set(talk.flatMap(Line.all)))
    recent.removeAll { $0.isSubset(of: talkLines) }
  }

  /// A request of the open talk ends with it.
  mutating func ask(for lines: Set<Line>) {
    guard !lines.isSubset(of: talkLines) else { return }
    recent.removeAll { $0 == lines }
    recent = recent.suffix(3) + [lines]
  }

  func awaits(_ part: Part) -> Bool { voice == part.voice && waiting.contains(part.line) }

  func needs(_ line: Line) -> Bool {
    talkLines.contains(line) || recent.contains { $0.contains(line) }
  }
}
