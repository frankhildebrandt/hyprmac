enum ShaderModule: Hashable, Sendable {
  case clouds, aurora, atmosphere, landscape

  var source: String {
    let effect =
      switch self {
      case .clouds: ShaderSource.clouds
      case .aurora: ShaderSource.aurora
      case .atmosphere: ShaderSource.atmosphere
      case .landscape: ShaderSource.landscape
      }
    return ShaderSource.common + "\n" + effect + "\n" + ShaderSource.fragment
  }
}
