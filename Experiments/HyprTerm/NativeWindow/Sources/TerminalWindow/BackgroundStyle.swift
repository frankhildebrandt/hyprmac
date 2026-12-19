public struct BackgroundStyle: Equatable, Sendable {
  public let opacity: Double
  public let shaderStyle: ShaderStyle

  public var drawsClouds: Bool { opacity > 0 && shaderStyle.drawsClouds }

  package init(opacity: Double, shaderStyle: ShaderStyle) {
    self.opacity = opacity
    self.shaderStyle = shaderStyle
  }
}
