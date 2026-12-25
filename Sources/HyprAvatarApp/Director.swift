import HyprAvatarControl
import HyprIPC

/// Directs the stage: turns the pages of a talk, lets the figure speak and ends what is over. The clock
/// decides whether that happens live or in a film.
@MainActor final class Director {
  typealias Equipment = (lights: LightTable, addons: [String: Addon])

  private(set) var state: StageState
  /// Autoplay has no caller to receive failures of a page turn.
  private(set) var playbackProblems: [String] = []
  private let clock: any StageClock
  private let voice: VoiceDesk
  private let equipment: () -> Equipment
  private let present: (StageState) -> Void
  /// Without a sound it only stops the last one.
  private let play: (Recording?) -> Void

  init(
    _ state: StageState, clock: any StageClock, voice: VoiceDesk,
    equipment: @escaping () -> Equipment, present: @escaping (StageState) -> Void,
    play: @escaping (Recording?) -> Void
  ) {
    self.state = state
    self.clock = clock
    self.voice = voice
    self.equipment = equipment
    self.present = present
    self.play = play
  }

  /// Show the first state. Its countdown may still be running.
  func start() {
    watch(state.timer)
    present(state)
  }

  func show(_ next: StageState) {
    if next.deck == nil { playbackProblems = [] }
    if next.timer != state.timer { watch(next.timer) }
    if next.speech == nil, state.speech != nil { play(nil) }
    state = next
    present(next)
  }

  /// Put a slide on the display. Its timer runs by the clock of the director.
  func show(_ slide: Display?, timer start: Countdown.Start = .goesOn, on next: inout StageState) {
    next.show(slide, timer: start, now: clock.now)
  }

  /// A talk that plays by itself also tells its length, because nobody has to turn its pages.
  func begin(_ deck: Deck) -> Message {
    playbackProblems = []
    var next = state
    next.open(equipment().addons)
    var reply = turn(&next, to: deck, after: -1, isNew: true)
    reply["seconds"] =
      deck.isPlaying ? (deck.length(voice.talkLengths) + Deck.farewell).rounded() : nil
    return reply
  }

  func go(_ target: String) throws -> Message {
    var next = state
    guard var deck = next.deck else {
      throw CommandError("There is no deck. Start one with avatar.deck.open.")
    }
    let last = deck.index
    let isNew = try deck.go(target)
    return turn(&next, to: deck, after: last, isNew: isNew)
  }

  func close() {
    clock.cancel("deck")
    var next = state
    next.close(equipment().addons)
    show(next)
  }

  /// The time of the current slide is over. After the last one the talk ends.
  func playOn() {
    if state.deck?.isAtEnd == true { return close() }
    guard let issues = try? go("next")["problems"] as? [String] else { return }
    for issue in issues {
      playbackProblems.removeAll { $0 == issue }
      playbackProblems.append(issue)
      if playbackProblems.count > 10 { playbackProblems.removeFirst() }
    }
  }

  /// Show the current slide of the deck and tell what belongs to it. A new slide also starts its show.
  private func turn(_ next: inout StageState, to deck: Deck, after last: Int, isNew: Bool)
    -> Message
  {
    var problems: [String] = []
    if isNew {
      let (lights, addons) = equipment()
      problems = next.direct(
        deck, after: last, lights: lights, addons: addons, now: clock.now,
        lengths: voice.talkLengths, visible: state.props)
      voice.speak(as: next.figure.addon)
      let visible = state.notices ?? []
      next.notices?.filter { !visible.contains($0) }.forEach(expire)
      if deck.slide.say == nil, next.deck?.slide.say != nil { next.speech = nil }
      if deck.slide.cut == true { next.cutHere() }
      deck.slide.gesture.map { next.play($0) }
      deck.slide.effect.map { next.play($0) }
    }
    let hasOwnCard = isNew && deck.display?.card != next.display?.card
    next.deck = deck
    show(
      deck.display,
      timer: hasOwnCard ? .again : isNew && deck.isAtFirstSlide ? .againWhenOver : .goesOn,
      on: &next)
    if last < 0, deck.isAtFirstSlide, let style = next.display?.projection {
      next.deck?.openingProjection = style
    }
    if isNew, let text = deck.slide.say {
      say(
        text, on: next, isSilent: deck.slide.silent == true, subtitles: deck.slide.subtitles)
    } else {
      show(next)
    }
    if deck.isPlaying {
      clock.set("deck", after: deck.duration(voice.lengths)) { [weak self] in self?.playOn() }
    } else {
      clock.cancel("deck")
    }
    var reply = deck.summary.merging(["accepted": true]) { $1 }
    reply["problems"] = problems.isEmpty ? nil : problems
    return reply
  }

  /// The words follow the sound if there is one. The speech leaves the state when it is over, a moment later,
  /// because the sound starts after the state has arrived. A silent speech takes the usual pace. Returns its length in seconds.
  @discardableResult
  func say(
    _ text: String, on stage: StageState, isSilent: Bool = false, subtitles: Bool? = nil
  ) -> Double {
    var next = stage
    let speech = Speech(
      text, after: next.speech, lengths: isSilent ? [:] : voice.lengths,
      words: isSilent ? [:] : voice.words, subtitles: subtitles)
    next.speech = speech
    show(next)
    play(isSilent ? nil : voice.sound(of: text))
    change("speech", after: speech.seconds + 0.3) { $0.speech = nil }
    return speech.seconds
  }

  func notify(_ patch: NoticePatch) throws -> Notice {
    var next = state
    let notice = try next.notify(patch)
    show(next)
    expire(notice)
    return notice
  }

  private func expire(_ notice: Notice) {
    let name = "notice " + notice.id
    guard notice.seconds > 0 else { return clock.cancel(name) }
    change(name, after: notice.seconds) { _ = $0.dismiss(notice.id) }
  }

  /// A pulse runs through the room at the end of a countdown that is still going on.
  private func watch(_ timer: Countdown?) {
    guard let seconds = timer?.ends.timeIntervalSince(clock.now), seconds > 0 else {
      return clock.cancel("timer")
    }
    change("timer", after: seconds) { $0.play(.pulse) }
  }

  /// Change the state that the stage has at that time.
  private func change(
    _ name: String, after seconds: Double, _ edit: @escaping (inout StageState) -> Void
  ) {
    clock.set(name, after: seconds) { [weak self] in
      guard let self else { return }
      var next = state
      edit(&next)
      show(next)
    }
  }

  /// The stage has built an add-on and knows its size.
  func measured(_ source: String, _ box: Box) {
    var next = state
    next.keep { $0.measure(source, box) }
    if next != state { show(next) }
  }
}
