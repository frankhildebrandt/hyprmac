import Testing

struct CinematicEffectTests {
  @Test(arguments: [
    "glyph-rain", "split-flap-wall", "punched-tape", "circuit-pulse", "mainframe-lamps",
  ])
  func glyphs(_ name: String) throws { try checkEffect(name) }
}
