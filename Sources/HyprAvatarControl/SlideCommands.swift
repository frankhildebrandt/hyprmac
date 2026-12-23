import HyprIPC

/// Commands that a slide runs when it appears, for example another light or a walk.
enum SlideCommands {
  static let limit = 12
  /// Named in the schema of a talk.
  static let names = usable.map(\.rawValue).sorted().joined(separator: ", ")
  private static let usable: Set<AvatarCommand> = [
    .setScene, .light, .gesture, .mood, .effect, .move, .turn, .camera, .use, .setProp,
    .removeProp, .callProp, .callAddon, .setNotice, .removeNotice,
  ]

  /// Each command is a list of its name and its values, as a client would send them.
  static func read(_ value: Any) throws -> [[String]] {
    guard let list = value as? [Any], list.count <= limit else {
      throw CommandError("Expected commands as a list of up to \(limit) commands")
    }
    return try list.map(command)
  }

  private static func command(_ value: Any) throws -> [String] {
    let example = #"Expected each of commands as a list such as ["avatar.light", "stage"]"#
    guard let parts = value as? [Any], let name = parts.first as? String else {
      throw CommandError(example)
    }
    let values = try parts.dropFirst().map { part in
      guard let text = try text(part) else { throw CommandError(example) }
      return text
    }
    let args = [name.replacing("_", with: ".")] + values
    guard let command = AvatarCommand(rawValue: args[0]), usable.contains(command) else {
      throw CommandError("A slide cannot run \(name). Expected one of \(names)")
    }
    try AvatarCommand.validated(args)
    return args
  }

  private static func text(_ value: Any) throws -> String? {
    if let object = value as? Message { return try Wire.encode(object) }
    return switch AddonValue(value) {
    case .text(let text): text
    case .number(let number): String(number)
    case .bool, nil: nil
    }
  }
}
