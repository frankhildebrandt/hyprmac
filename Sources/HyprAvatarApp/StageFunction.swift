import Foundation
import HyprAvatarControl
import HyprConfig

/// A function of the figure, the room or a prop that is on the stage.
struct StageFunction: Identifiable {
  /// The command up to the name of the function.
  private let call: [String]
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
    of addon: AddonManifest, id: String, _ calls: AddonCalls, command: AvatarCommand
  ) -> [StageFunction] {
    addon.functions.sorted { $0.key < $1.key }.map { name, function in
      StageFunction(
        call: [command.rawValue, id, name], name: name,
        description: function.description, parameters: function.parameters,
        values: calls[name]?.values ?? function.defaults)
    }
  }
}

extension StageFunction {
  /// The parameter whose values can be buttons. Further numbers keep their last values, anything else needs the form.
  var choice: (name: String, values: [String])? {
    let lists = parameters.filter { $0.value.choices != nil }
    let others = parameters.values.filter { $0.choices == nil }
    guard lists.count == 1, let list = lists.first, let values = list.value.choices,
      others.allSatisfy({ $0.kind == .number || $0.kind == .integer })
    else { return nil }
    return (list.key, values)
  }

  /// The only parameter if that is a switch.
  private var flag: String? {
    parameters.count == 1 ? parameters.first { $0.value.kind == .boolean }?.key : nil
  }

  /// A button for every value of its choice.
  func choices(_ text: AppText) -> [StageAction]? {
    guard let choice else { return nil }
    return choice.values.compactMap { value in
      (try? command([choice.name: .text(value)])).map {
        StageAction(
          text(value.readable), calling: $0, isOn: values[choice.name] == .text(value))
      }
    }
  }

  /// A single button that calls the function or turns it on and off.
  func button(_ text: AppText) -> StageAction? {
    let isOn = flag.map { values[$0] == .bool(true) } ?? false
    let changes = flag.map { [$0: AddonValue.bool(!isOn)] } ?? [:]
    guard flag != nil || parameters.isEmpty, let args = try? command(changes) else { return nil }
    return StageAction(text(name.readable), calling: args, isOn: isOn)
  }
}

extension String {
  /// An identifier such as idle-mix or rightArm as words.
  var readable: String {
    let words = replacing(/[-_]+/, with: " ").replacing(/([a-z])([A-Z])/) {
      "\($0.1) \($0.2.lowercased())"
    }
    return words.prefix(1).uppercased() + words.dropFirst()
  }
}

extension AddonManifest {
  /// Its name, translated if it belongs to the app. A copy with an ID of its own also shows that.
  func title(for id: String, _ text: AppText) -> String {
    let name = Self.bundled.contains(self.id) ? text(name) : name
    return id == self.id ? name : "\(name) (\(id))"
  }
}
