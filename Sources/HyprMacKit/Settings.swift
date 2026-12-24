import Foundation
import HyprConfig

typealias Shortcut = HyprConfig.Shortcut

struct Settings {
  var language: AppLanguage?
  var gap = 8.0
  var animation = Animation()
  var focusMouse = false
  var dragPreview = true
  var streamApps = Set<String>()
  var liveResizeApps = Set<String>()
  var capturedApps: Set<String> { streamApps.subtracting(liveResizeApps) }
  var bindings: [String: [String]] = [:]
  var rules: [Rule] = []
  var workspaceRules: [String: WorkspaceRule] = [:]
  var actions: [NamedAction] = []

  func streams(_ id: String, bundle: String, in desktop: Desktop) -> Bool {
    guard capturedApps.contains(bundle), max(animation.layout, animation.move, animation.resize) > 0
    else { return false }
    return desktop.areas.keys.contains { display in
      guard let name = desktop.visible[display] else { return false }
      return desktop.spaces[name]?.order.contains(id) == true
    }
  }

  static func read(_ url: URL) throws -> Settings {
    var settings = Settings()
    if FileManager.default.fileExists(atPath: url.path) {
      let declarations = try Lua.read(url)
      for declaration in declarations { try declaration.check { try settings.apply($0) } }
      for declaration in declarations { try declaration.check(settings.checkActionBinding) }
    }
    return settings
  }

  mutating func apply(_ fields: [String]) throws {
    switch (fields.first, fields.count) {
    case ("workspace.clear_rule", 2):
      workspaceRules[fields[1]] = nil
    case ("workspace.clear_apps", 2):
      workspaceRules[fields[1]]?.apps = nil
    case ("workspace.set_apps", 3):
      let name = fields[1]
      guard var rule = workspaceRules[name] else { throw CommandError("Unknown workspace rule") }
      rule.apps = try appRows(fields[2], for: name)
      workspaceRules[name] = rule
    case ("workspace", 4...5), ("workspace.set_rule", 4):
      let name = fields[1]
      try WorkspaceRule.validateName(name)
      if fields[0] == "workspace", workspaceRules[name] != nil {
        throw CommandError("Duplicate workspace name")
      }
      guard let layout = Layout(rawValue: fields[3]) else { throw CommandError("Invalid layout") }
      var rule = try WorkspaceRule(monitor: fields[2], layout: layout)
      rule.ruleIndex = workspaceRules[name]?.ruleIndex ?? rules.count
      rule.apps = fields.count == 5 ? try appRows(fields[4], for: name) : workspaceRules[name]?.apps
      workspaceRules[name] = rule
    case ("stream", 2), ("live_resize", 2):
      try Command.validateBundle(fields[1])
      if fields[0] == "stream" {
        streamApps.insert(fields[1])
      } else {
        liveResizeApps.insert(fields[1])
      }
    case ("option", 3): try setOption(fields[1], fields[2])
    case ("bezier", 5):
      let points = fields.dropFirst().compactMap { Double($0) }
      guard points.count == 4, points.allSatisfy({ (0...1).contains($0) }) else {
        throw CommandError("Invalid curve")
      }
      animation.curve = points
    case ("bind", 3...):
      let command = Array(fields.dropFirst(2))
      _ = try Command.parse(command)
      let key = fields[1].lowercased()
      let shortcut = try Shortcut(key)
      guard try !bindings.keys.contains(where: { try Shortcut($0) == shortcut }) else {
        throw CommandError("Duplicate key binding")
      }
      bindings[key] = command
    case ("action", 3...):
      try addStep(Array(fields.dropFirst(2)), toAction: fields[1])
    case ("rule", 4...5):
      guard let floating = Bool(fields[3]) else { throw CommandError("Invalid rule") }
      let title = fields.count == 5 ? fields[4] : nil
      guard !fields[1].isEmpty || title?.isEmpty == false else {
        throw CommandError("A rule without a bundle ID needs a title")
      }
      rules.append(
        Rule(
          bundle: fields[1], title: title,
          workspace: fields[2].isEmpty ? nil : fields[2], floating: floating))
    default: throw CommandError("Invalid declaration")
    }
  }

  private mutating func setOption(_ name: String, _ value: String) throws {
    switch name {
    case "language": language = try AppLanguage(value)
    case "gap":
      guard let points = Double(value), (0...128).contains(points) else {
        throw CommandError("Invalid gap")
      }
      gap = points
    case "focus_mouse": focusMouse = try flag(value)
    case "drag_preview": dragPreview = try flag(value)
    case "layout_ms": animation.layout = try milliseconds(value)
    case "move_ms": animation.move = try milliseconds(value)
    case "resize_ms": animation.resize = try milliseconds(value)
    default: throw CommandError("Unknown option")
    }
  }

  private func flag(_ value: String) throws -> Bool {
    guard let flag = Bool(value) else { throw CommandError("Expected boolean") }
    return flag
  }

  private func milliseconds(_ value: String) throws -> Int {
    guard let duration = Int(value), (0...2000).contains(duration) else {
      throw CommandError("Invalid duration")
    }
    return duration
  }

  private func appRows(_ value: String, for name: String) throws -> WorkspaceApps {
    let others = workspaceRules.filter { $0.key != name }.values.compactMap(\.apps)
    let rows = try AppRow.parse(value, excluding: Set(others.flatMap(\.rows).flatMap(\.apps)))
    let listed = Set(rows.flatMap(\.apps))
    let earlier = rules.prefix(workspaceRules[name]?.ruleIndex ?? rules.count)
    return WorkspaceApps(rows: rows, precedingRules: earlier.filter { listed.contains($0.bundle) })
  }
}
