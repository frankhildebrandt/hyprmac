import HyprAvatarControl
import HyprIPC

/// Who is on the stage and with which voice every figure speaks.
struct VoiceCast: Equatable, Sendable {
  /// The figure that speaks now.
  var figure: String
  /// The figure with which a talk begins. An open talk gives the stage back to it.
  private let opening: String
  /// All figures of the app. A silent one has no voice.
  private let voices: [String: Voice?]

  init(_ figure: String, opening: String? = nil, voices: [String: Voice?]) {
    (self.figure, self.opening, self.voices) = (figure, opening ?? figure, voices)
  }

  var voice: Voice? { voice(of: figure) }
  var all: Set<Voice> { Set(voices.values.compactMap(\.self)) }

  /// Who speaks how, without the silent ones.
  var message: Message { voices.compactMapValues { $0?.message } }

  func voice(of figure: String) -> Voice? { voices[figure] ?? nil }

  func voice(for passage: Passage) -> Voice? {
    guard let uses = passage.uses else { return voice }
    return voice(of: uses.last { voices[$0] != nil } ?? opening)
  }

  /// The sentences of the figures that have a voice.
  func parts(of passages: [Passage]) -> [Part] {
    passages.flatMap { passage in
      voice(for: passage).map { voice in
        Line.all(in: passage.text).map { Part(voice: voice, line: $0) }
      } ?? []
    }
  }
}
