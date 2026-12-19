import Foundation

/// Parse only literal option calls and number tables. A project is never a Lua program.
struct ProjectDeclarations {
  let background: BackgroundStyle
  var controls = ShaderOptions()

  init?(_ source: String, fallback: BackgroundStyle) {
    var opacity = fallback.opacity
    var shader = fallback.shaderStyle.shader
    var strength = fallback.shaderStyle.opacity
    var seen = Set<Substring>()
    var statement = ""
    for line in source.split(whereSeparator: \.isNewline) {
      let text = line.prefix(upTo: line.range(of: "--")?.lowerBound ?? line.endIndex)
        .trimmingCharacters(in: .whitespaces)
      if text.isEmpty { continue }
      statement += " " + text
      guard text.hasSuffix(")") || text.hasSuffix(");") else { continue }
      defer { statement = "" }
      if let table = statement.wholeMatch(
        of: /\h*shader\h*\(\h*("[a-z0-9-]+"|'[a-z0-9-]+')\h*,\h*\{([^{}]*)\}\h*\);?/)
      {
        let name = String(table.1.dropFirst().dropLast())
        guard let fields = Self.fields(table.2), controls.add(name, fields: fields) else {
          return nil
        }
        continue
      }
      guard
        let match = statement.wholeMatch(
          of:
            /\h*option\h*\(\h*("[a-z_]+"|'[a-z_]+')\h*,\h*("[a-z0-9-]+"|'[a-z0-9-]+'|[0-9.]+)\h*\);?/
        )
      else { return nil }
      let key = match.1.dropFirst().dropLast()
      guard seen.insert(key).inserted else { return nil }
      switch key {
      case "background_shader":
        guard
          let value = WindowSettings.BackgroundShader(
            rawValue: String(match.2.dropFirst().dropLast()))
        else { return nil }
        shader = value
      case "background_opacity", "background_shader_opacity":
        guard let value = Double(match.2), (0...1).contains(value) else { return nil }
        if key == "background_opacity" { opacity = value } else { strength = value }
      default: return nil
      }
    }
    guard statement.isEmpty else { return nil }
    background = BackgroundStyle(
      opacity: opacity, shaderStyle: ShaderStyle(shader: shader, opacity: strength))
  }

  private static func fields(_ table: Substring) -> [String]? {
    var entries = table.split(separator: ",", omittingEmptySubsequences: false)
    if entries.last?.allSatisfy(\.isWhitespace) == true { entries.removeLast() }
    guard (1...4).contains(entries.count) else { return nil }
    var fields: [String] = []
    for entry in entries {
      guard
        let match = entry.wholeMatch(
          of: /\h*([a-z_]+)\h*=\h*(-?[0-9.]+(?:[eE][+-]?[0-9]+)?)\h*/)
      else { return nil }
      fields.append(String(match.1))
      fields.append(String(match.2))
    }
    return fields
  }
}
