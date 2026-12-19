public struct ShaderStyle: Equatable, Sendable {
  public let shader: WindowSettings.BackgroundShader
  public let opacity: Double
  public let settings: [String: Double]
  let uniforms: SIMD4<Float>

  public var drawsClouds: Bool { shader.isEffect && opacity > 0 }

  package init(
    shader: WindowSettings.BackgroundShader, opacity: Double, settings: [String: Double] = [:]
  ) {
    self.shader = shader
    self.opacity = opacity
    var values: [String: Double] = [:]
    var vector = SIMD4<Float>(1, 1, 0, 0)
    for (index, parameter) in shader.parameters.enumerated() {
      let value = settings[parameter.name] ?? parameter.initial
      values[parameter.name] = value
      vector[index] = Float(value)
    }
    self.settings = values
    uniforms = vector
  }
}
