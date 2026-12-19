import Foundation

/// Resolve each path against its ancestors once, when loading the trusted Lua file.
struct ProjectShaders: Sendable {
  struct Rule {
    let path: [String]
    let shader: WindowSettings.BackgroundShader?
    let opacity: Double?

    init?(_ fields: [String]) {
      guard fields.count == 4,
        fields[1].hasPrefix("/") || fields[1].hasPrefix("~/") || fields[1] == "~"
      else { return nil }
      let expanded = (fields[1] as NSString).expandingTildeInPath
      let directory = URL(filePath: expanded, directoryHint: .isDirectory)
      path = directory.resolvingSymlinksInPath().standardizedFileURL.pathComponents
      shader = WindowSettings.BackgroundShader(rawValue: fields[2])
      opacity = Double(fields[3])
      guard fields[2].isEmpty || shader != nil,
        fields[3].isEmpty || opacity.map({ (0...1).contains($0) }) == true
      else { return nil }
    }
  }

  private let fallback: ShaderStyle
  private var styles: [[String]: ShaderStyle] = [:]
  var changesAppearance: Bool {
    styles.values.contains { $0 != fallback && ($0.drawsClouds || fallback.drawsClouds) }
  }

  init(_ rules: [Rule], fallback: ShaderStyle) {
    self.fallback = fallback
    for rule in rules.sorted(by: { $0.path.count < $1.path.count }) {
      let parent = style(for: rule.path)
      styles[rule.path] = ShaderStyle(
        shader: rule.shader ?? parent.shader, opacity: rule.opacity ?? parent.opacity)
    }
  }

  func style(for components: [String]) -> ShaderStyle {
    var path = components
    while !path.isEmpty {
      if let style = styles[path] { return style }
      path.removeLast()
    }
    return fallback
  }
}
