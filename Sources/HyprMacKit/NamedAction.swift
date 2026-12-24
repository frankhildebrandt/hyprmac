import HyprIPC

/// A name for commands that the user composed in Lua.
struct NamedAction: Equatable {
  static let run = "action.run"
  let name: String
  var steps: [[String]]
}

extension Settings {
  func action(_ name: String) throws -> NamedAction {
    guard let action = actions.first(where: { $0.name == name }) else {
      throw CommandError("Unknown action")
    }
    return action
  }

  mutating func addStep(_ command: [String], toAction name: String) throws {
    guard name.utf8.count <= 256 else { throw CommandError("Expected a shorter action name") }
    guard command.first != NamedAction.run else {
      throw CommandError("An action cannot run another action")
    }
    try checkCommand(command)
    if let index = actions.firstIndex(where: { $0.name == name }) {
      actions[index].steps.append(command)
    } else {
      actions.append(NamedAction(name: name, steps: [command]))
    }
  }

  /// HyprAvatar repeats a wrong value for its callers. Here it would show a part of the file.
  func checkCommand(_ command: [String]) throws {
    do { _ = try Command.parse(command) } catch {
      guard ToolApp.other(for: command) == .avatar else { throw error }
      throw CommandError("Unknown avatar command or invalid arguments")
    }
  }

  /// A shortcut may name an action that is declared further down in the file.
  func checkActionBinding(_ fields: [String]) throws {
    guard fields.starts(with: ["bind"]), fields[2] == NamedAction.run else { return }
    _ = try action(fields[3])
  }
}
