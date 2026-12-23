import HyprIPC

/// An object on the stage. Its calls hold the last values of each declared function.
package struct Prop: Codable, Equatable, Sendable {
  package struct Call: Codable, Equatable, Sendable {
    /// A new number plays the same call again. 0 means that nobody has called it yet.
    package private(set) var serial = 0
    package private(set) var values: [String: AddonValue]
    package private(set) var previous: [String: AddonValue]

    init(_ defaults: [String: AddonValue]) { (values, previous) = (defaults, defaults) }

    mutating func play(_ next: [String: AddonValue]) {
      (serial, previous, values) = (serial + 1, values, next)
    }
  }

  package static let limit = 24

  package let id: String
  package let addon: String
  package private(set) var source: String
  package var x = 1.0
  package var y = 0.0
  package var z = 0.0
  package var yaw = 0.0
  package var scale = 1.0
  package private(set) var calls: [String: Call]

  package init(id: String, addon: Addon) {
    self.id = id
    self.addon = addon.manifest.id
    source = addon.source
    calls = addon.manifest.functions.mapValues { Call($0.defaults) }
  }

  package mutating func call(_ name: String, _ values: String, of addon: Addon) throws {
    guard let function = addon.manifest.functions[name], var call = calls[name] else {
      throw CommandError("\(id) has no function \(name)")
    }
    call.play(try function.values(values, keeping: call.values))
    calls[name] = call
  }

  /// The same prop with another version of the add-on. Values that no longer fit start again.
  package func updated(to addon: Addon) -> Prop {
    guard addon.source != source else { return self }
    var next = Prop(id: id, addon: addon)
    for field in Self.numbers { next[keyPath: field.path] = self[keyPath: field.path] }
    for (name, function) in addon.manifest.functions {
      if let call = calls[name], function.accepts(call.values), function.accepts(call.previous) {
        next.calls[name] = call
      }
    }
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
    addon = fields.removeValue(forKey: "addon") as? String
    numbers = fields
  }

  package func applied(to prop: Prop) throws -> Prop {
    guard addon == nil || addon == prop.addon else {
      throw CommandError("\(id) already uses \(prop.addon). Remove it first or choose another ID.")
    }
    var prop = prop
    for (name, value) in numbers {
      guard let field = Prop.numbers.first(where: { $0.name == name }) else {
        throw CommandError("Unknown prop field " + name)
      }
      try field.write(value, to: &prop)
    }
    return prop
  }
}
