import HyprAvatarControl

/// Keeps the recording of the figure and its speech together. Whoever ends one of them ends the other.
struct TakePlayback {
  /// What becomes audible.
  struct Start {
    let sound: Recording?
    let seconds: Double
  }

  /// The number of the speech that belongs to the recording. Missing while it does not run.
  private var speech: Int?
  var isRunning: Bool { speech != nil }

  /// The figure may have started, moved or stopped its recording since the last state, or somebody else speaks now.
  mutating func follow(
    _ next: inout StageState, after last: StageState, _ equipment: Director.Equipment
  ) -> Start? {
    switch next.figure.playhead(after: last.figure) {
    case .runs(let start):
      guard let take = equipment.take(next.figure.addon) else { return nil }
      let spoken = Speech(
        take.transcript, from: start, after: last.speech, subtitles: next.figure.showsSubtitles)
      (next.speech, speech) = (spoken, spoken.serial)
      return Start(
        sound: take.sound?.suffix(from: start), seconds: max(0, take.transcript.seconds - start))
    case .rests:
      if isRunning, next.speech?.serial == speech { next.speech = nil }
      speech = nil
    case nil:
      guard isRunning, next.speech?.serial != speech else { return nil }
      speech = nil
      equipment.addons[next.figure.addon].map { next.figure.pause($0) }
    }
    return nil
  }
}

/// The functions of a figure that was made of a recording.
extension StageSource {
  enum Playhead {
    case runs(from: Double)
    case rests
  }

  /// What has happened to the recording since the last state, or nil if it goes on. The page treats calls that it sees
  /// for the first time as finished, so another figure rests.
  fileprivate func playhead(after last: StageSource) -> Playhead? {
    guard addon == last.addon else { return .rests }
    func isNew(_ name: String) -> Bool { calls?[name]?.serial != last.calls?[name]?.serial }
    func isPlayed(_ name: String) -> Bool { isNew(name) && calls?[name]?.serial != 0 }
    if isPlayed("pause") { return .rests }
    if isPlayed("seek"), case .number(let start) = calls?["seek"]?.values["at"] {
      return .runs(from: start)
    }
    if isPlayed("play") { return .runs(from: 0) }
    return ["play", "seek"].contains(where: isNew) ? .rests : nil
  }

  fileprivate var showsSubtitles: Bool {
    calls?["subtitles"]?.values["shown"] != .bool(false)
  }

  /// Go to this second of the recording and play from there. visible is the figure that the stage shows until now.
  mutating func seek(_ seconds: Double, _ addon: Addon, after visible: StageSource) {
    let earlier = visible.addon == self.addon ? visible.calls : nil
    try? calls?.play("seek", "{\"at\":\(seconds)}", of: addon, after: earlier)
  }

  mutating func pause(_ addon: Addon, after visible: StageSource? = nil) {
    let earlier = visible?.addon == self.addon ? visible?.calls : nil
    try? calls?.play("pause", "{}", of: addon, after: earlier)
  }
}
