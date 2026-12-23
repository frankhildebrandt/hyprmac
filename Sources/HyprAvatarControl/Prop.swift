import HyprIPC

/// An object on the stage. Its calls hold the last values of each declared function.
package struct Prop: Codable, Equatable, Sendable {
  package static let limit = 24

  package let id: String
  package let addon: String
  package private(set) var source: String
  package var x = 1.0
  package var y = 0.0
  package var z = 0.0
  package var yaw = 0.0
  package var scale = 1.0
  package private(set) var calls: AddonCalls

  package init(id: String, addon: Addon) {
    self.id = id
    self.addon = addon.manifest.id
    source = addon.source
    calls = AddonCalls(of: addon)
  }

  package mutating func call(_ name: String, _ values: String, of addon: Addon) throws {
    try calls.play(name, values, of: addon)
  }

  /// The same prop with another version of the add-on. Values that no longer fit start again.
  package func updated(to addon: Addon) -> Prop {
    guard addon.source != source else { return self }
    var next = Prop(id: id, addon: addon)
    for field in Self.numbers { next[keyPath: field.path] = self[keyPath: field.path] }
    next.calls = calls.carried(to: addon)
    return next
  }
}

/// A partial change to one prop. The ID alone places a prop of the same name.
package struct PropPatch {
  package let id: String
  package let addon: String?
  private let numbers: Message

  package init(_ json: String) throws {
    var fields = try AddonFunction.decode(json)
    guard let id = fields.removeValue(forKey: "id") as? String,
      ScenePatch.matches(id, ScenePatch.idPattern)
    else { throw CommandError("Every prop needs an ID of letters, digits, _ or -") }
    self.id = id
    try ObjectFields.expect(fields, only: ScenePatch.names(in: Self.schema), in: "prop")
    addon = fields.removeValue(forKey: "addon") as? String
    numbers = fields
  }

  package func applied(to prop: Prop) throws -> Prop {
    guard addon == nil || addon == prop.addon else {
      throw CommandError("\(id) already uses \(prop.addon). Remove it first or choose another ID.")
    }
    var prop = prop
    try Prop.numbers.write(numbers, to: &prop, owner: "prop")
    return prop
  }
}
