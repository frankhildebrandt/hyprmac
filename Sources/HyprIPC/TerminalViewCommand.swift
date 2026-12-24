/// View actions never carry input or commands for the shell.
public enum TerminalViewCommand: Sendable, Equatable {
  public enum Section: String, CaseIterable, Sendable {
    case background, colors, font
  }

  case open(Section)
  case set(Key, String)
  case shader(String, String, Double)
  case reset
  case save
  case restore

  public enum Key: String, CaseIterable, Sendable {
    case shader = "background_shader"
    case opacity = "background_opacity"
    case shaderOpacity = "background_shader_opacity"
    case foreground = "foreground_color"
    case background = "background_color"
    case cursor = "cursor_color"
    case family = "font_family"
    case size = "font_size"

    public static let sizes = 8...48

    public func accepts(_ value: String) -> Bool {
      guard !value.isEmpty, value.utf8.count <= 256 else { return false }
      switch self {
      case .opacity, .shaderOpacity:
        return Double(value).map { (0...1).contains($0) } == true
      case .size: return Int(value).map(Self.sizes.contains) == true
      case .foreground, .background, .cursor:
        if self == .cursor && value == "auto" { return true }
        return value.wholeMatch(of: /#[a-fA-F0-9]{6}/) != nil
      case .family:
        return !value.unicodeScalars.contains { $0.properties.generalCategory == .control }
      case .shader: return value.wholeMatch(of: /[a-z][a-z0-9-]*/) != nil
      }
    }
  }

  package static let actions = [
    Action(
      "terminal.view.open", ["section"], "Open HyprTerm settings for background, colors or font.",
      stringFields: ["section"], choices: ["section": Section.allCases.map(\.rawValue)]),
    Action(
      "terminal.view.set", ["key", "value"],
      "Change only this window. Use 0–1 for opacity, #RRGGBB for colors and 8–48 for font size.",
      stringFields: ["key", "value"], choices: ["key": Key.allCases.map(\.rawValue)]),
    Action(
      "terminal.view.shader", ["shader", "parameter", "value"],
      "Adjust a named shader in this window. Use the same parameter and range as in Lua.",
      stringFields: ["shader", "parameter", "value"]),
    Action("terminal.view.reset", [], "Use the Lua defaults in this window. Does not save."),
    Action(
      "terminal.view.save", [], "Save this window’s appearance as the default for new windows."),
    Action("terminal.view.restore", [], "Reload the saved appearance into this window."),
  ]

  package init(_ args: [String]) throws {
    if args.count == 2, args[0] == "terminal.view.open", let section = Section(rawValue: args[1]) {
      self = .open(section)
    } else if args.count == 3, args[0] == "terminal.view.set",
      let key = Key(rawValue: args[1]), key.accepts(args[2])
    {
      self = .set(key, args[2])
    } else if args.count == 4, args[0] == "terminal.view.shader", Key.shader.accepts(args[1]),
      args[2].wholeMatch(of: /[a-z][a-z_]*/) != nil, let number = Double(args[3]), number.isFinite
    {
      self = .shader(args[1], args[2], number)
    } else if args == ["terminal.view.reset"] {
      self = .reset
    } else if args == ["terminal.view.save"] {
      self = .save
    } else if args == ["terminal.view.restore"] {
      self = .restore
    } else {
      throw CommandError("Invalid HyprTerm appearance request")
    }
  }
}
