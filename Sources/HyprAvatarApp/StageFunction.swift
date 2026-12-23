import Foundation
import HyprAvatarControl

/// A function of the figure, the room or a prop that is on the stage.
struct StageFunction: Identifiable {
  /// The command up to the name of the function.
  private let call: [String]
  /// The name of the figure, the room or the prop.
  let owner: String
  let name: String
  let description: String
  let parameters: [String: AddonParameter]
  /// The values of the last call.
  let values: [String: AddonValue]

  var id: [String] { call }

  /// The complete command. Values that are not in changes stay as they are.
  func command(_ changes: [String: AddonValue]) throws -> [String] {
    call + [String(decoding: try JSONEncoder().encode(changes), as: UTF8.self)]
  }

  /// All functions of one thing on the stage by their names.
  static func all(
    of addon: AddonManifest, owner: String, _ calls: AddonCalls, command: AvatarCommand,
    id: String
  ) -> [StageFunction] {
    addon.functions.sorted { $0.key < $1.key }.map { name, function in
      StageFunction(
        call: [command.rawValue, id, name], owner: owner, name: name,
        description: function.description, parameters: function.parameters,
        values: calls[name]?.values ?? function.defaults)
    }
  }
}

extension StageActions {
  var functions: [StageFunction] {
    [state.figure, state.place].flatMap { source in
      functions(source.addon, source.calls ?? [:], .callAddon, id: source.addon)
    }
      + state.props.flatMap { functions($0.addon, $0.calls, .callProp, id: $0.id) }
  }

  private func functions(
    _ addon: String, _ calls: AddonCalls, _ command: AvatarCommand, id: String
  ) -> [StageFunction] {
    guard let addon = addons.first(where: { $0.id == addon }) else { return [] }
    return StageFunction.all(
      of: addon, owner: addon.title(for: id), calls, command: command, id: id)
  }
}

extension AddonManifest {
  /// Its name. A copy with an ID of its own also shows that.
  func title(for id: String) -> String { id == self.id ? name : "\(name) (\(id))" }
}
