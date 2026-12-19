struct ShaderOptions: Sendable {
  typealias Shader = WindowSettings.BackgroundShader
  private var values: [Shader: [String: Double]] = [:]

  mutating func add(_ name: String, fields: [String]) -> Bool {
    guard let shader = Shader(rawValue: name), values[shader] == nil,
      !fields.isEmpty, fields.count.isMultiple(of: 2)
    else { return false }
    let parameters = shader.parameters
    var options: [String: Double] = [:]
    for index in stride(from: 0, to: fields.count, by: 2) {
      let key = fields[index]
      guard let parameter = parameters.first(where: { $0.name == key }),
        let number = Double(fields[index + 1]), parameter.range.contains(number),
        options[key] == nil
      else { return false }
      options[key] = number
    }
    values[shader] = options
    return true
  }

  func apply(to style: BackgroundStyle, overrides: ShaderOptions? = nil) -> BackgroundStyle {
    let source = style.shaderStyle
    var controls = values[source.shader] ?? [:]
    controls.merge(overrides?.values[source.shader] ?? [:]) { _, project in project }
    let configured = ShaderStyle(shader: source.shader, opacity: source.opacity, settings: controls)
    return BackgroundStyle(opacity: style.opacity, shaderStyle: configured)
  }
}
