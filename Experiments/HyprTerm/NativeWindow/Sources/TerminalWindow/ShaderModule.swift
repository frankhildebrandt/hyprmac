enum ShaderModule: Hashable, Sendable {
  case clouds, aurora, atmosphere, landscape, glyphs, cinema, noir, futurism, cosmos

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
      }
    return ShaderSource.common + "\n" + effect + "\n" + ShaderSource.fragment
  }
}
