import HyprIPC

/// The checked content of addon.json. One add-on is one figure, one room, one prop or one design.
package struct AddonManifest: Equatable, Sendable {
  package enum Kind: String, CaseIterable, Sendable { case avatar, room, prop, design }

  /// Complete add-ons that HyprAvatar brings along. Their folders lie next to the page of the stage.
  package static let bundled = [live, "open-points"]
  /// The figure for the live camera picture of the user.
  package static let live = "live"
  package static let builtIn = ["axo", "construct", "hologram"] + bundled
  static let idPattern = "^[a-z0-9][a-z0-9-]{0,47}$"
  static let filePattern = "^([A-Za-z0-9_-][A-Za-z0-9._-]*/)*[A-Za-z0-9_-][A-Za-z0-9._-]*\\.m?js$"
  static let maxFunctions = 32
  private static let fields = [
    "format", "id", "name", "kind", "main", "prompt", "functions", "scene", "space", "behavior",
    "design", "gestures", "moods",
  ]

  package let id: String
  package let name: String
  package let kind: Kind
  /// The module. A design has none.
  package let main: String
  package let functions: [String: AddonFunction]
  let isWheel: Bool
  /// Tells a model in a few words what this is and when to use it.
  package let prompt: String
  /// The walls of a room. Without them the whole floor is free.
  package let space: RoomSpace?
  package let design: Design?
  /// The shared gestures and moods that suit a figure. Without a list all of them do.
  package let gestures: [Gesture]?
  package let moods: [Mood]?
  /// The light that a room brings along.
  package let light: Room?
  private let json: String

  /// Only the app itself may use a reserved ID.
  package init(_ json: String, isBundled: Bool = false) throws {
    guard json.utf8.count <= 65_536 else {
      throw CommandError("Expected addon.json of up to 64 KiB")
    }
    let fields = try WrittenJSON.object(json, in: "addon.json")
    try ObjectFields.expect(fields, only: Self.fields, in: "addon.json")
    guard fields["format"] as? Int == 1 else { throw CommandError("Expected format 1") }
    id = try Self.text("id", in: fields, matching: Self.idPattern)
    guard isBundled || !Self.builtIn.contains(id) else {
      throw CommandError("The id \(id) is reserved")
    }
    name = try Self.text("name", in: fields, matching: "^[^\\p{Cc}]{1,60}$")
    prompt = try Self.text("prompt", in: fields, matching: "^[^\\p{Cc}]{1,400}$")
    guard let kind = Kind(rawValue: fields["kind"] as? String ?? "") else {
      throw CommandError("Expected avatar, room, prop or design as kind")
    }
    self.kind = kind
    isWheel = fields["behavior"] as? String == "wheel"
    guard fields["behavior"] == nil || (kind == .prop && isWheel) else {
      throw CommandError("Only a prop can declare behavior \"wheel\"")
    }
    if kind == .design {
      try ObjectFields.expect(
        fields, only: ["format", "id", "name", "kind", "prompt", "design"], in: "a design")
      design = try Design(fields["design"] ?? Message())
      main = ""
    } else {
      guard fields["design"] == nil else { throw CommandError("Only a design can declare design") }
      design = nil
      main = try Self.text("main", in: fields, matching: Self.filePattern)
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
    guard kind == .avatar || (fields["gestures"] == nil && fields["moods"] == nil) else {
      throw CommandError("Only a figure can declare gestures or moods")
    }
    gestures = try Self.names("gestures", in: fields)
    moods = try Self.names("moods", in: fields)
    space = try fields["space"].map(RoomSpace.init)
    light = try fields["scene"].map {
      try ScenePatch(Wire.encode(ObjectFields($0, in: "scene").rest)).applied(to: Room())
    }
    self.json = json
  }

  /// What the folder of the add-on must contain.
  package var files: [String] { design?.files ?? [main] }

  /// The introduction that agents read before they use the add-on.
  package var introduction: Message { ["addon": id, "name": name, "prompt": prompt] }

  /// The functions as declared, with their descriptions and parameters.
  package func declaredFunctions() throws -> Any {
    try Wire.decode(json)["functions"] ?? Message()
  }

  private static func names<Name: RawRepresentable<String> & CaseIterable>(
    _ field: String, in fields: Message
  ) throws -> [Name]? {
    guard let value = fields[field] else { return nil }
    let names = (value as? [String])?.map(Name.init)
    guard let names, !names.contains(where: { $0 == nil }) else {
      let known = Name.allCases.map(\.rawValue).joined(separator: ", ")
      throw CommandError("Expected \(field) as a list of \(known)")
    }
    return names.compactMap(\.self)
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
