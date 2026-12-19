enum ShaderModule: Hashable, Sendable {
  case clouds, aurora, atmosphere, landscape, glyphs, cinema, noir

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
      }
    return ShaderSource.common + "\n" + effect + "\n" + ShaderSource.fragment
  }
}
