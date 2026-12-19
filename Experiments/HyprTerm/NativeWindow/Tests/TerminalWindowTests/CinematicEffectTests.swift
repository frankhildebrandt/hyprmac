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

  @Test(arguments: ["blinds-noir", "rain-on-glass", "wet-neon", "night-windows", "long-exposure"])
  func noir(_ name: String) throws { try checkEffect(name) }

  @Test(arguments: [
    "synth-horizon", "light-corridor", "monolith-dawn", "hologram-solids", "reactor-shaft",
  ])
  func futurism(_ name: String) throws { try checkEffect(name) }

  @Test(arguments: [
    "event-horizon", "ringed-giant", "total-eclipse", "brass-orrery", "orbital-night",
  ])
  func cosmos(_ name: String) throws { try checkEffect(name) }

  @Test(arguments: [
    "lamplight-snow", "pine-parallax", "lava-crust", "deep-jellies", "starling-swarm",
  ])
  func nature(_ name: String) throws { try checkEffect(name) }

  @Test(arguments: [
    "halftone-tide", "paper-canyon", "deco-fans", "kintsugi-veins", "stained-glass",
  ])
  func artwork(_ name: String) throws { try checkEffect(name) }

  @Test(arguments: [
    "magnetic-filings", "zen-rake", "clockwork-depth", "vinyl-groove", "harmonograph",
  ])
  func mechanics(_ name: String) throws { try checkEffect(name) }
}
