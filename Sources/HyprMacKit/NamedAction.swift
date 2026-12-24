/// A name for commands that the user composed in Lua.
struct NamedAction: Codable, Equatable {
  static let run = "action.run"
  let name: String
  var steps: [[String]]
}

extension Settings {
  func action(_ name: String) throws -> NamedAction {
    guard let action = actions.first(where: { $0.name == name }) else {
      throw CommandError("Unknown action " + name)
    }
    return action
  }

  mutating func addStep(_ command: [String], toAction name: String) throws {
    guard name.utf8.count <= 256 else { throw CommandError("Expected a shorter action name") }
    guard command.first != NamedAction.run else {
      throw CommandError("An action cannot run another action: " + name)
    }
    _ = try Command.parse(command)
    if let index = actions.firstIndex(where: { $0.name == name }) {
      actions[index].steps.append(command)
    } else {
      actions.append(NamedAction(name: name, steps: [command]))
    }
  }

  /// A shortcut may name an action that is declared further down in the file.
  func checkActionBindings() throws {
    for command in bindings.values where command.first == NamedAction.run {
      _ = try action(command[1])
    }
  }
}
