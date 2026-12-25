import Foundation
import HyprAvatarControl
import HyprIPC

/// What the slides of a talk do on the stage, next to their display.
extension StageState {
  /// The current slide starts now. Rehearsal and skipped slides use the same planned times as a film.
  mutating func direct(
    _ deck: Deck, after last: Int, lights: LightTable, addons: [String: Addon], now: Date,
    lengths: [Line: Double], visible: [Prop]
  ) -> [String] {
    var problems: [String] = []
    let index = deck.index
    if last < 0 || index != last + 1 {
      let starts = deck.starts(at: now, lengths: lengths)
      if last < 0 { problems = rehearse(deck, starts: starts, lights: lights, addons: addons) }
      problems += prepare(deck, after: last, starts: starts, lights: lights, addons: addons)
    }
    problems += direct(
      deck.slides[index].commands ?? [], on: index, lights: lights, addons: addons, now: now,
      visible: visible)
    if index != last + 1 { settleProps(after: visible, addons: addons, exceptAt: now) }
    var seen = Set<String>()
    return problems.filter { seen.insert($0).inserted }
  }

  /// The page has to know the figure of a recorded talk before the recording starts.
  mutating func bring(_ take: String, _ equipment: Director.Equipment) {
    let use = [AvatarCommand.use.rawValue, take]
    try? apply(use, lights: equipment.lights, addons: equipment.addons)
  }

  /// Run the commands of a slide. The answer names the ones that fail, they do not hold up the talk.
  mutating func direct(
    _ commands: [[String]], on index: Int, lights: LightTable, addons: [String: Addon], now: Date,
    visible: [Prop] = []
  ) -> [String] {
    commands.compactMap { command in
      do {
        try apply(command, lights: lights, addons: addons, now: now, visible: visible)
      } catch {
        return "In slide \(index + 1): \(command[0]): \(error.localizedDescription)"
      }
      return nil
    }
  }

  /// Go through a talk on a copy of the stage. The answer names every command that will fail. Whether a
  /// notice can still be removed depends on the time that the talk takes, so that is left out.
  private func rehearse(
    _ deck: Deck, starts: [Date], lights: LightTable, addons: [String: Addon]
  ) -> [String] {
    var stage = self
    let first = deck.index
    stage.replayProps(from: starts[0], until: starts[first])
    return deck.slides.enumerated().flatMap { index, slide in
      let commands = (slide.commands ?? []).filter { $0[0] != AvatarCommand.removeNotice.rawValue }
      let issues = stage.direct(
        commands, on: index, lights: lights, addons: addons, now: starts[index])
      if index == first && first > 0 {
        stage.settleProps(after: props, addons: addons, exceptAt: starts[first])
      }
      return issues
    }
  }

  mutating func replayProps(from start: Date, until now: Date) {
    for index in props.indices { props[index].replay(from: start, until: now) }
  }
}
