import Foundation

/// Resolve each path against its ancestors once, when loading the trusted Lua file.
struct ProjectShaders: Sendable {
  struct Rule {
    let path: [String]
    let shader: WindowSettings.BackgroundShader?
    let opacity: Double?
    let shaderOpacity: Double?

    init?(_ fields: [String]) {
      guard fields.count == 5,
        fields[1].hasPrefix("/") || fields[1].hasPrefix("~/") || fields[1] == "~"
      else { return nil }
      let expanded = (fields[1] as NSString).expandingTildeInPath
      let directory = URL(filePath: expanded, directoryHint: .isDirectory)
      path = directory.resolvingSymlinksInPath().standardizedFileURL.pathComponents
      shader = WindowSettings.BackgroundShader(rawValue: fields[2])
      shaderOpacity = Double(fields[3])
      opacity = Double(fields[4])
      guard fields[2].isEmpty || shader != nil,
        fields[3].isEmpty || shaderOpacity.map({ (0...1).contains($0) }) == true,
        fields[4].isEmpty || opacity.map({ (0...1).contains($0) }) == true
      else { return nil }
    }
  }

  private let fallback: BackgroundStyle
  private var styles: [[String]: BackgroundStyle] = [:]
  var changesAppearance: Bool {
    styles.values.contains { $0 != fallback && ($0.drawsClouds || fallback.drawsClouds) }
  }

  init(_ rules: [Rule], fallback: BackgroundStyle) {
    self.fallback = fallback
    for rule in rules.sorted(by: { $0.path.count < $1.path.count }) {
      let parent = style(for: rule.path)
      let shader = ShaderStyle(
        shader: rule.shader ?? parent.shaderStyle.shader,
        opacity: rule.shaderOpacity ?? parent.shaderStyle.opacity)
      styles[rule.path] = BackgroundStyle(
        opacity: rule.opacity ?? parent.opacity, shaderStyle: shader)
    }
  }

  func style(for components: [String]) -> BackgroundStyle {
    var path = components
    while !path.isEmpty {
      if let style = styles[path] { return style }
      path.removeLast()
    }
    return fallback
  }
}
