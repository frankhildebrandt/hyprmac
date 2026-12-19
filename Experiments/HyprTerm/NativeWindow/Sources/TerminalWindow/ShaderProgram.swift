struct ShaderProgram: Sendable {
  let module: ShaderModule
  let variant: UInt32
  let first: ShaderParameter
  let second: ShaderParameter

  init(
    _ module: ShaderModule, _ variant: UInt32, _ first: ShaderParameter, _ second: ShaderParameter
  ) {
    self.module = module
    self.variant = variant
    self.first = first
    self.second = second
  }
}

extension WindowSettings.BackgroundShader {
  var program: ShaderProgram {
    switch self {
    case .none, .random, .hotPinkClouds, .turquoiseClouds, .violetClouds, .blueClouds, .greenClouds,
      .amberClouds, .redClouds:
      .init(.clouds, 0, .init("coverage", 0.5, 0...1), .init("glow", 1, 0...2))
    case .rainbowClouds:
      .init(.clouds, 1, .init("coverage", 0.5, 0...1), .init("glow", 1, 0...2))
    case .sunsetClouds:
      .init(.clouds, 2, .init("coverage", 0.5, 0...1), .init("glow", 1, 0...2))
    case .aurora:
      .init(.aurora, 0, .init("curtain_height", 0.48, 0.1...0.9), .init("rays", 0.6, 0...1))
    case .auroraIce:
      .init(.aurora, 1, .init("curtain_height", 0.48, 0.1...0.9), .init("rays", 0.6, 0...1))
    case .auroraRose:
      .init(.aurora, 2, .init("curtain_height", 0.48, 0.1...0.9), .init("rays", 0.6, 0...1))
    case .auroraAmber:
      .init(.aurora, 3, .init("curtain_height", 0.48, 0.1...0.9), .init("rays", 0.6, 0...1))
    case .water:
      .init(.atmosphere, 0, .init("wave_height", 0.55, 0...1), .init("caustics", 0.65, 0...1))
    case .starfield:
      .init(.atmosphere, 1, .init("density", 0.65, 0.05...1), .init("twinkle", 0.55, 0...1))
    case .rainbow:
      .init(.atmosphere, 2, .init("arc_width", 0.18, 0.04...0.5), .init("saturation", 0.88, 0...1))
    case .psychedelic:
      .init(.atmosphere, 3, .init("symmetry", 7, 3...14), .init("warp", 0.6, 0...1))
    case .fireflies:
      .init(.landscape, 0, .init("density", 0.58, 0.05...1), .init("glow", 0.7, 0...1.5))
    case .contours:
      .init(
        .landscape, 1, .init("interval", 0.075, 0.025...0.2), .init("line_width", 0.05, 0.02...0.2))
    case .silk:
      .init(.landscape, 2, .init("folds", 6, 2...12), .init("sheen", 0.7, 0...1.5))
    case .glyphRain:
      .init(.glyphs, 0, .init("trail_length", 14, 4...32), .init("depth_falloff", 0.55, 0.2...0.9))
    case .splitFlapWall:
      .init(.glyphs, 1, .init("flip_rate", 0.08, 0.01...0.4), .init("panel_gap", 0.06, 0.02...0.15))
    case .punchedTape:
      .init(
        .glyphs, 2, .init("hole_density", 0.45, 0.1...0.8), .init("tape_angle", 0.35, -1.2...1.2))
    case .circuitPulse:
      .init(
        .glyphs, 3, .init("pulse_density", 0.2, 0.05...0.6), .init("trace_width", 0.08, 0.03...0.18)
      )
    case .mainframeLamps:
      .init(.glyphs, 4, .init("lamp_activity", 0.25, 0...0.8), .init("filament_lag", 0.7, 0.4...2))
    case .projectorDust:
      .init(.cinema, 0, .init("beam_width", 0.32, 0.1...0.8), .init("dust_amount", 0.5, 0...1))
    case .cathodeRoll:
      .init(.cinema, 1, .init("curvature", 0.12, 0...0.35), .init("roll_strength", 0.25, 0...0.6))
    case .tapeTracking:
      .init(.cinema, 2, .init("tracking_error", 0.3, 0...1), .init("chroma_shift", 0.006, 0...0.02))
    case .anamorphicDrift:
      .init(.cinema, 3, .init("streak_length", 0.45, 0.1...1), .init("bokeh_stretch", 1.7, 1...2.5))
    case .celluloidBurn:
      .init(.cinema, 4, .init("edge_glow", 0.4, 0.1...0.8), .init("burn_extent", 0.35, 0.1...0.7))
    case .blindsNoir:
      .init(.noir, 0, .init("slat_angle", 0.18, -0.6...0.6), .init("smoke_amount", 0.35, 0...1))
    case .rainOnGlass:
      .init(.noir, 1, .init("drop_density", 0.4, 0.1...0.9), .init("refraction", 0.25, 0...0.6))
    case .wetNeon:
      .init(.noir, 2, .init("wetness", 0.6, 0.1...1), .init("neon_hue_shift", 0, -0.5...0.5))
    case .nightWindows:
      .init(.noir, 3, .init("lit_ratio", 0.18, 0.02...0.6), .init("haze", 0.3, 0...0.8))
    case .longExposure:
      .init(.noir, 4, .init("lane_spread", 0.4, 0.1...0.9), .init("curve_bend", 0.35, -1...1))
    case .synthHorizon:
      .init(
        .futurism, 0, .init("horizon_height", 0.55, 0.3...0.8), .init("sun_size", 0.18, 0.05...0.35)
      )
    case .lightCorridor:
      .init(
        .futurism, 1, .init("frame_spacing", 1.6, 0.6...4), .init("corridor_roll", 0, -0.5...0.5))
    case .monolithDawn:
      .init(
        .futurism, 2, .init("slab_height", 0.5, 0.2...0.8), .init("shaft_strength", 0.35, 0...0.8))
    case .hologramSolids:
      .init(
        .futurism, 3, .init("wire_width", 0.004, 0.002...0.012),
        .init("scan_strength", 0.2, 0...0.6))
    case .reactorShaft:
      .init(.futurism, 4, .init("ring_count", 9, 4...18), .init("core_glow", 0.35, 0.1...0.7))
    case .eventHorizon:
      .init(.cosmos, 0, .init("disk_tilt", 0.22, 0.05...0.6), .init("doppler_bias", 0.5, 0...1))
    case .ringedGiant:
      .init(.cosmos, 1, .init("ring_tilt", 0.28, 0.05...0.8), .init("band_turbulence", 0.3, 0...1))
    case .totalEclipse:
      .init(.cosmos, 2, .init("corona_reach", 0.45, 0.15...1), .init("filament_detail", 5, 2...10))
    case .brassOrrery:
      .init(.cosmos, 3, .init("orbit_tilt", 0.45, 0.1...1), .init("brass_sheen", 0.3, 0...0.7))
    case .orbitalNight:
      .init(.cosmos, 4, .init("city_density", 0.3, 0.05...0.8), .init("limb_glow", 0.35, 0.1...0.7))
    case .lamplightSnow:
      .init(.nature, 0, .init("flake_density", 0.45, 0.1...0.9), .init("wind_drift", 0.2, -1...1))
    case .pineParallax:
      .init(.nature, 1, .init("tree_density", 0.6, 0.2...1), .init("mist_height", 0.35, 0...0.8))
    case .lavaCrust:
      .init(.nature, 2, .init("crack_width", 0.07, 0.02...0.2), .init("heat", 0.4, 0.1...0.8))
    case .deepJellies:
      .init(
        .nature, 3, .init("pulse_depth", 0.25, 0.05...0.5), .init("tentacle_length", 0.4, 0.1...0.8)
      )
    case .starlingSwarm:
      .init(
        .nature, 4, .init("flock_density", 0.6, 0.2...1), .init("fold_strength", 0.45, 0.1...0.9))
    case .halftoneTide:
      .init(.artwork, 0, .init("dot_contrast", 0.5, 0.1...1), .init("misregister", 0.12, 0...0.4))
    case .paperCanyon:
      .init(.artwork, 1, .init("layer_count", 7, 3...10), .init("shadow_depth", 0.4, 0...0.8))
    case .decoFans:
      .init(.artwork, 2, .init("fan_rings", 5, 2...10), .init("sheen_width", 0.35, 0.1...0.8))
    case .kintsugiVeins:
      .init(
        .artwork, 3, .init("vein_width", 0.025, 0.01...0.07), .init("shard_tint", 0.15, 0...0.5))
    case .stainedGlass:
      .init(
        .artwork, 4, .init("lead_width", 0.06, 0.02...0.14), .init("glass_saturation", 0.6, 0...1))
    case .magneticFilings:
      .init(
        .mechanics, 0, .init("filing_length", 0.7, 0.3...1.2), .init("pole_distance", 0.5, 0.2...1))
    case .zenRake:
      .init(
        .mechanics, 1, .init("groove_spacing", 0.035, 0.015...0.08),
        .init("stone_influence", 0.3, 0.1...0.7))
    case .clockworkDepth:
      .init(
        .mechanics, 2, .init("tooth_depth", 0.08, 0.03...0.16),
        .init("balance_swing", 0.6, 0.1...1.2))
    case .vinylGroove:
      .init(
        .mechanics, 3, .init("groove_contrast", 0.3, 0.05...0.7),
        .init("highlight_width", 0.16, 0.05...0.4))
    case .harmonograph:
      .init(.mechanics, 4, .init("frequency_ratio", 1.5, 1...3), .init("trace_decay", 0.5, 0.1...1))
    }
  }
}
