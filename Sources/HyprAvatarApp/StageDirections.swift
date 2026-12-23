import Foundation
import HyprAvatarControl
import HyprIPC

/// What the slides of a talk do on the stage, next to their display.
extension StageState {
  /// Run the commands of a slide. The answer names the ones that fail, they do not hold up the talk.
  mutating func direct(
    _ commands: [[String]], lights: LightTable, addons: [String: Addon], now: Date? = nil
  ) -> [String] {
    commands.compactMap { command in
      do { try apply(command, lights: lights, addons: addons, now: now) } catch {
        return "\(command[0]): \((error as? CommandError)?.message ?? error.localizedDescription)"
      }
      return nil
    }
  }

  /// Go through a talk on a copy of the stage. The answer names every command that will fail. Whether a
  /// notice can still be removed depends on the time that the talk takes, so that is left out.
  func rehearse(_ deck: Deck, lights: LightTable, addons: [String: Addon]) -> [String] {
    var stage = self
    return deck.slides.enumerated().flatMap { index, slide in
      let commands = (slide.commands ?? []).filter { $0[0] != AvatarCommand.removeNotice.rawValue }
      return stage.direct(commands, lights: lights, addons: addons)
        .map { "In slide \(index + 1): " + $0 }
    }
  }
}
