import Foundation
import HyprConfig
import HyprIPC

extension WindowSettings {
  /// Without a file the defaults apply. One mistake rejects the whole file.
  static func read(_ file: URL) throws -> Options {
    var options = Options()
    let file = file.resolvingSymlinksInPath()
    guard FileManager.default.fileExists(atPath: file.path) else { return options }
    guard try file.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile == true else {
      throw CommandError("Expected a regular file")
    }
    let rows = try LuaReader.read(file, declarations: TerminalDeclarations.program)
    // A shortcut may stand above the tool that it opens.
    for row in rows.filter({ $0[1] == "tool" }) + rows.filter({ $0[1] != "tool" }) {
      do { try options.add(Array(row.dropFirst())) } catch let error as CommandError {
        throw LuaFault.at(row[0].isEmpty ? nil : row[0], error.message)
      }
    }
    return options
  }

  struct Options {
    var language: AppLanguage?
    var linkTarget = BrowserLinkTarget.newWindow
    var appearance = TerminalAppearance()
    var projects: [ProjectShaders.Rule] = []
    var keys: [String: String] = [:]
    var tools: [TerminalTool] = []
    var toolKeys: [String: ToolShortcut] = [:]
  }
}

/// The messages appear on screen, so they must not contain values from the file.
extension WindowSettings.Options {
  fileprivate mutating func add(_ fields: [String]) throws {
    switch fields[0] {
    case "tool":
      guard let tool = TerminalTool(fields) else { throw CommandError("Invalid tool") }
      guard !has(tool: tool.name) else { throw CommandError("Repeated tool name") }
      tools.append(tool)
    case "shader":
      guard fields.count > 2, appearance.controls.add(fields[1], fields: Array(fields.dropFirst(2)))
      else { throw CommandError("Invalid or repeated shader options") }
    case "project":
      guard let rule = ProjectShaders.Rule(fields),
        !projects.contains(where: { $0.path == rule.path })
      else { throw CommandError("Invalid or repeated project rule") }
      projects.append(rule)
    case "option" where fields.count == 3: try set(fields[1], to: fields[2])
    case "bind" where fields.count > 2: try bind(fields)
    default: throw CommandError("Invalid declaration")
    }
  }

  private func has(tool name: String) -> Bool { tools.contains { $0.name == name } }

  private mutating func set(_ name: String, to value: String) throws {
    switch name {
    case "language": language = try AppLanguage(value)
    case "link_target":
      guard let target = BrowserLinkTarget(rawValue: value) else {
        throw CommandError("Expected new_window, new_tab or window: and a name")
      }
      linkTarget = target
    default:
      guard let key = TerminalViewCommand.Key(rawValue: name) else {
        throw CommandError("Unknown option")
      }
      try appearance.set(key, to: value)
    }
  }

  private mutating func bind(_ fields: [String]) throws {
    guard let shortcut = ToolShortcut(fields[1]) else { throw CommandError("Invalid shortcut") }
    let letter = shortcut.modifiers == .command ? shortcut.key : nil
    guard !toolKeys.values.contains(shortcut), !keys.values.contains(where: { $0 == letter })
    else { throw CommandError("Repeated shortcut") }

    let action = fields[2]
    if action == TerminalToolCommand.action.name {
      guard fields.count == 4, has(tool: fields[3]) else {
        throw CommandError("Expected the name of a tool")
      }
      guard toolKeys.updateValue(shortcut, forKey: fields[3]) == nil else {
        throw CommandError("Repeated action")
      }
    } else {
      guard fields.count == 3, Self.menuActions.contains(action) else {
        throw CommandError("Expected a HyprTerm action")
      }
      guard let letter, ("a"..."z").contains(letter) else {
        throw CommandError("Expected cmd and a letter")
      }
      guard keys.updateValue(letter, forKey: action) == nil else {
        throw CommandError("Repeated action")
      }
    }
  }

  private static let menuActions = [
    TerminalWindowCommand.close.action.name, TerminalCommand.copy.rawValue,
    TerminalCommand.paste.rawValue, TerminalSessionCommand.showName,
    TerminalSessionCommand.backgroundName,
  ]
}
