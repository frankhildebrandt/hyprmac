public struct ShaderParameter: Sendable {
  public let name: String
  public let initial: Double
  public let range: ClosedRange<Double>

  init(_ name: String, _ initial: Double, _ range: ClosedRange<Double>) {
    self.name = name
    self.initial = initial
    self.range = range
  }
}

extension WindowSettings.BackgroundShader {
  public var parameters: [ShaderParameter] {
    guard self != .none else { return [] }
    return [
      ShaderParameter("speed", 1, 0...4),
      ShaderParameter("scale", 1, 0.25...4),
      ShaderParameter("coverage", 0.5, 0...1),
      ShaderParameter("glow", 1, 0...2),
    ]
  }
}
