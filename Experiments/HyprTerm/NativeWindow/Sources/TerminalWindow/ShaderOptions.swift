struct ShaderOptions: Sendable, Equatable {
  typealias Shader = WindowSettings.BackgroundShader
  private var values: [Shader: [String: Double]] = [:]

  mutating func set(_ name: String, parameter: String, to value: Double) -> (
    Shader, ShaderParameter
  )? {
    guard let shader = Shader(rawValue: name),
      let control = shader.parameters.first(where: { $0.name == parameter }),
      control.range.contains(value)
    else { return nil }
    values[shader, default: [:]][parameter] = value
    return (shader, control)
  }

  func value(for shader: Shader, parameter: ShaderParameter) -> Double {
    values[shader]?[parameter.name] ?? parameter.initial
  }

  mutating func add(_ name: String, fields: [String]) -> Bool {
    guard let shader = Shader(rawValue: name), values[shader] == nil,
      !fields.isEmpty, fields.count.isMultiple(of: 2)
    else { return false }
    for index in stride(from: 0, to: fields.count, by: 2) {
      let key = fields[index]
      guard values[shader]?[key] == nil, let number = Double(fields[index + 1]),
        set(name, parameter: key, to: number) != nil
      else { return false }
    }
    return true
  }

  func apply(to style: BackgroundStyle, baseColor: UInt32, overrides: ShaderOptions? = nil)
    -> BackgroundStyle
  {
    let source = style.shaderStyle
    var controls = values[source.shader] ?? [:]
    controls.merge(overrides?.values[source.shader] ?? [:]) { _, project in project }
    let configured = ShaderStyle(
      shader: source.shader, opacity: source.opacity, settings: controls, baseColor: baseColor)
    return BackgroundStyle(opacity: style.opacity, shaderStyle: configured)
  }
}
