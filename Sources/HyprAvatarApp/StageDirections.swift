import HyprAvatarControl
import HyprIPC

/// What the slides of a talk do on the stage, next to their display.
extension StageState {
  /// Run the commands of a slide. The answer names the ones that fail, they do not hold up the talk.
  mutating func direct(
    _ slide: Deck.Slide, lights: LightTable, addons: [String: Addon]
  ) -> [String] {
    (slide.commands ?? []).compactMap { command in
      do { try apply(command, lights: lights, addons: addons) } catch {
        return "\(command[0]): \((error as? CommandError)?.message ?? error.localizedDescription)"
      }
      return nil
    }
  }

  /// Go through a talk on a copy of the stage. The answer names every command that will fail.
  func rehearse(_ deck: Deck, lights: LightTable, addons: [String: Addon]) -> [String] {
    var stage = self
    return deck.slides.enumerated().flatMap { index, slide in
      stage.direct(slide, lights: lights, addons: addons).map { "In slide \(index + 1): " + $0 }
    }
  }
}
