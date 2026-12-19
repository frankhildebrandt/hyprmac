enum ShaderModule: Hashable, Sendable {
  case clouds, aurora, atmosphere, landscape, glyphs, cinema

  var source: String {
    let effect =
      switch self {
      case .clouds: ShaderSource.clouds
      case .aurora: ShaderSource.aurora
      case .atmosphere: ShaderSource.atmosphere
      case .landscape: ShaderSource.landscape
      case .glyphs: ShaderSource.glyphs
      case .cinema: ShaderSource.cinema
      }
    return ShaderSource.common + "\n" + effect + "\n" + ShaderSource.fragment
  }
}
