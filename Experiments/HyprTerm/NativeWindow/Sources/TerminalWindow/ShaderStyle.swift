public struct ShaderStyle: Equatable, Sendable {
  public let shader: WindowSettings.BackgroundShader
  public let opacity: Double

  public var drawsClouds: Bool { shader != .none && opacity > 0 }

  package init(shader: WindowSettings.BackgroundShader, opacity: Double) {
    self.shader = shader
    self.opacity = opacity
  }
}
