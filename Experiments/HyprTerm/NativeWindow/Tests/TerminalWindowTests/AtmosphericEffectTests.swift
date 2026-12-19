import TerminalWindow
import Testing

struct AtmosphericEffectTests {
  @Test(arguments: [
    "rainbow-clouds", "sunset-clouds", "aurora", "aurora-ice", "aurora-rose", "aurora-amber",
    "water", "starfield", "rainbow", "psychedelic", "fireflies", "contours", "silk",
  ])
  func rendersAMovingBackdropWithIndependentControls(_ name: String) throws {
    try checkEffect(name)
  }
}
