import HyprAvatarControl
import HyprIPC

/// Everything that happens in a film and when, known before its first picture.
struct FilmScript {
  /// A state of the stage as the page receives it.
  struct Cue {
    let seconds: Double
    let state: Message
  }

  /// The stage before the first slide.
  let opening: Message
  let cues: [Cue]
  let sound: Soundtrack
  /// The add-ons that appear.
  let sources: Set<String>
  let seconds: Double
  /// Commands of slides that did not work.
  let problems: [String]
}

/// A talk with everything it needs to become a film. Later changes of the live stage do not touch it.
@MainActor struct FilmTalk {
  /// Turns its own pages.
  let deck: Deck
  let stage: StageState
  let voice: VoiceDesk
  let lights: LightTable
  let addons: [String: Addon]
  /// The sound and the words of a recorded figure.
  let recording: (String) -> TakeSound?

  /// Everything the figures say aloud.
  var words: [Passage] { deck.words() }

  /// Direct the talk like the live one, but with a clock that jumps from one event to the next. A prop finds its
  /// free spot as soon as its size is known. The film ends with the last slide and does not tidy up.
  func script(_ sizes: [String: Box] = [:]) -> FilmScript {
    let clock = FilmClock()
    var (cues, sound, sources) = ([FilmScript.Cue](), Soundtrack(), Set<String>())
    var director: Director?
    defer { director = nil }
    /// A measured state follows in place of one with an unknown size.
    func present(_ state: StageState) {
      var measured = state
      for (source, box) in sizes { measured.measure(source, box) }
      guard measured == state else { return director?.show(measured) ?? () }
      sources.formUnion(state.sources.compactMap(\.source))
      cues.append(cue(state, clock))
    }
    var stage = stage
    if let take = deck.take { stage.bring(take, (lights, addons, recording)) }
    let show = Director(
      stage, clock: clock, voice: voice, equipment: { (lights, addons, recording) },
      present: present, play: { sound.play($0, at: clock.seconds) })
    director = show
    show.start()
    let opening = cues.removeFirst()
    let problems = show.begin(deck)["problems"] as? [String] ?? []
    while show.state.deck?.isAtEnd == false, clock.step() {}
    let last = show.state.deck?.duration(voice.lengths) ?? 0
    let end = clock.seconds + last - Deck.farewell
    while clock.step(until: end) {}
    return FilmScript(
      opening: opening.state, cues: cues, sound: sound, sources: sources, seconds: end,
      problems: problems)
  }

  private func cue(_ state: StageState, _ clock: FilmClock) -> FilmScript.Cue {
    FilmScript.Cue(seconds: clock.seconds, state: (try? state.message(now: clock.now)) ?? [:])
  }
}
