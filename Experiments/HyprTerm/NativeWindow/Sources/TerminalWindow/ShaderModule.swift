enum ShaderModule: String, CaseIterable, Sendable {
  case clouds, aurora, atmosphere, landscape, glyphs, cinema, noir, futurism, cosmos, nature,
    artwork, mechanics

  var source: String {
    let effect =
      switch self {
      case .clouds: ShaderSource.clouds
      case .aurora: ShaderSource.aurora
      case .atmosphere: ShaderSource.atmosphere
      case .landscape: ShaderSource.landscape
      case .glyphs: ShaderSource.glyphs
      case .cinema: ShaderSource.cinema
      case .noir: ShaderSource.noir
      case .futurism: ShaderSource.futurism
      case .cosmos: ShaderSource.cosmos
      case .nature: ShaderSource.nature
      case .artwork: ShaderSource.artwork
      case .mechanics: ShaderSource.mechanics
      }
    return ShaderSource.common + "\n" + effect + "\n" + ShaderSource.fragment
  }
}
