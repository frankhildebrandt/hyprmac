import Testing

struct CinematicEffectTests {
  @Test(arguments: [
    "glyph-rain", "split-flap-wall", "punched-tape", "circuit-pulse", "mainframe-lamps",
  ])
  func glyphs(_ name: String) throws { try checkEffect(name) }

  @Test(arguments: [
    "projector-dust", "cathode-roll", "tape-tracking", "anamorphic-drift", "celluloid-burn",
  ])
  func cinema(_ name: String) throws { try checkEffect(name) }
}
