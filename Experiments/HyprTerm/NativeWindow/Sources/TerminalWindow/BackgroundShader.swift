extension WindowSettings {
  public enum BackgroundShader: String, CaseIterable, Sendable {
    case none, random
    case hotPinkClouds = "hot-pink-clouds"
    case turquoiseClouds = "turquoise-clouds"
    case violetClouds = "violet-clouds"
    case blueClouds = "blue-clouds"
    case greenClouds = "green-clouds"
    case amberClouds = "amber-clouds"
    case redClouds = "red-clouds"
    case rainbowClouds = "rainbow-clouds"
    case sunsetClouds = "sunset-clouds"
    case aurora
    case auroraIce = "aurora-ice"
    case auroraRose = "aurora-rose"
    case auroraAmber = "aurora-amber"
    case water
    case starfield
    case rainbow
    case psychedelic
    case fireflies
    case contours
    case silk
    case glyphRain = "glyph-rain"
    case splitFlapWall = "split-flap-wall"
    case punchedTape = "punched-tape"
    case circuitPulse = "circuit-pulse"
    case mainframeLamps = "mainframe-lamps"
    case projectorDust = "projector-dust"
    case cathodeRoll = "cathode-roll"
    case tapeTracking = "tape-tracking"
    case anamorphicDrift = "anamorphic-drift"
    case celluloidBurn = "celluloid-burn"
    case blindsNoir = "blinds-noir"
    case rainOnGlass = "rain-on-glass"
    case wetNeon = "wet-neon"
    case nightWindows = "night-windows"
    case longExposure = "long-exposure"
    case synthHorizon = "synth-horizon"
    case lightCorridor = "light-corridor"
    case monolithDawn = "monolith-dawn"
    case hologramSolids = "hologram-solids"
    case reactorShaft = "reactor-shaft"
    case eventHorizon = "event-horizon"
    case ringedGiant = "ringed-giant"
    case totalEclipse = "total-eclipse"
    case brassOrrery = "brass-orrery"
    case orbitalNight = "orbital-night"
    case lamplightSnow = "lamplight-snow"
    case pineParallax = "pine-parallax"
    case lavaCrust = "lava-crust"
    case deepJellies = "deep-jellies"
    case starlingSwarm = "starling-swarm"
    case halftoneTide = "halftone-tide"
    case paperCanyon = "paper-canyon"
    case decoFans = "deco-fans"
    case kintsugiVeins = "kintsugi-veins"
    case stainedGlass = "stained-glass"
    case magneticFilings = "magnetic-filings"
    case zenRake = "zen-rake"
    case clockworkDepth = "clockwork-depth"
    case vinylGroove = "vinyl-groove"
    case harmonograph

    public var isEffect: Bool { self != .none && self != .random }
  }
}
