import HyprIPC

/// The checked content of addon.json. One add-on is one figure, one room or one prop.
package struct AddonManifest: Equatable, Sendable {
  package enum Kind: String, CaseIterable, Sendable { case avatar, room, prop }

  package static let builtIn = ["axo", "construct"]
  static let idPattern = "^[a-z0-9][a-z0-9-]{0,47}$"
  static let filePattern = "^([A-Za-z0-9_-][A-Za-z0-9._-]*/)*[A-Za-z0-9_-][A-Za-z0-9._-]*\\.m?js$"
  static let maxFunctions = 32
  private static let fields: Set = [
    "format", "id", "name", "kind", "main", "prompt", "functions", "scene", "space", "behavior",
  ]

  package let id: String
  package let name: String
  package let kind: Kind
  package let main: String
  package let functions: [String: AddonFunction]
  let isWheel: Bool
  /// Tells a model in a few words what this is and when to use it.
  package let prompt: String
  /// The walls of a room. Without them the whole floor is free.
  package let space: RoomSpace?
  private let scene: String?
  private let json: String

  package init(_ json: String) throws {
    guard json.utf8.count <= 65_536, let fields = try? Wire.decode(json) else {
      throw CommandError("Expected addon.json as a JSON object of up to 64 KiB")
    }
    try Manifest.expect(fields, only: Self.fields, in: "addon.json")
    guard fields["format"] as? Int == 1 else { throw CommandError("Expected format 1") }
    id = try Self.text("id", in: fields, matching: Self.idPattern)
    guard !Self.builtIn.contains(id) else { throw CommandError("The id \(id) is reserved") }
    name = try Self.text("name", in: fields, matching: "^[^\\p{Cc}]{1,60}$")
    main = try Self.text("main", in: fields, matching: Self.filePattern)
    prompt = try Self.text("prompt", in: fields, matching: "^[^\\p{Cc}]{1,400}$")
    guard let kind = Kind(rawValue: fields["kind"] as? String ?? "") else {
      throw CommandError("Expected avatar, room or prop as kind")
    }
    self.kind = kind
    isWheel = fields["behavior"] as? String == "wheel"
    guard fields["behavior"] == nil || (kind == .prop && isWheel) else {
      throw CommandError("Only a prop can declare behavior \"wheel\"")
    }
    let entries = try Manifest.objects(fields["functions"], in: "functions")
    guard entries.count <= Self.maxFunctions else {
      throw CommandError("Expected up to \(Self.maxFunctions) functions")
    }
    functions = try Dictionary(
      uniqueKeysWithValues: entries.map { ($0, try AddonFunction($0, $1)) })
    if isWheel { try Wheel.check(functions) }
    guard kind == .room || (fields["scene"] == nil && fields["space"] == nil) else {
      throw CommandError("Only a room can declare a scene or a space")
    }
    space = try fields["space"].map(RoomSpace.init)
    scene = try (fields["scene"] as? Message).map(Wire.encode)
    self.json = json
    _ = try light()
  }

  /// The light that a room brings along.
  package func light() throws -> Room? {
    try scene.map { try ScenePatch($0).applied(to: Room()) }
  }

  /// The introduction that agents read before they use the add-on.
  package var introduction: Message { ["addon": id, "name": name, "prompt": prompt] }

  /// The functions as declared, with their descriptions and parameters.
  package func declaredFunctions() throws -> Any {
    try Wire.decode(json)["functions"] ?? Message()
  }

  private static func text(_ name: String, in fields: Message, matching pattern: String) throws
    -> String
  {
    guard let text = fields[name] as? String, ScenePatch.matches(text, pattern) else {
      throw CommandError("Missing or invalid \(name) in addon.json")
    }
    return text
  }
}
