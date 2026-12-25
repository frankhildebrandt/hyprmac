import HyprIPC

/// The last call of one function. It is the state that the stage draws.
package struct AddonCall: Codable, Equatable, Sendable {
  /// A new number plays the same call again. 0 shows the current values without playing.
  package private(set) var serial = 0
  private var lastPlayed: Int?
  private var sequence: Int { lastPlayed ?? serial }
  package private(set) var values: [String: AddonValue]
  package private(set) var previous: [String: AddonValue]

  init(_ defaults: [String: AddonValue]) { (values, previous) = (defaults, defaults) }

  mutating func play(_ next: [String: AddonValue]) {
    (serial, previous, values) = (sequence + 1, values, next)
    lastPlayed = nil
  }

  /// The page keeps its clock when a slide recreates the same prop in one frame.
  mutating func follow(_ visible: AddonCall) {
    serial = max(serial, visible.sequence + 1)
  }

  /// A reset and the next call can arrive together in a single frame.
  mutating func reset(_ next: [String: AddonValue], after visible: AddonCall? = nil) {
    let last = max(sequence, visible?.sequence ?? 0)
    lastPlayed = last == 0 ? nil : last
    (serial, previous, values) = (0, next, next)
  }
}

/// The last call of every function that a figure, a room or a prop declares.
package typealias AddonCalls = [String: AddonCall]

extension AddonCalls {
  package init(of addon: Addon) {
    self = addon.manifest.functions.mapValues { AddonCall($0.defaults) }
  }

  /// A call that follows a visible one of the same function is always a new one.
  package mutating func play(
    _ name: String, _ values: String, of addon: Addon, after visible: Self? = nil
  ) throws {
    guard var function = addon.manifest.functions[name], var call = self[name] else {
      throw CommandError("\(addon.manifest.id) has no function \(name)")
    }
    if addon.manifest.isWheel && name == "draw" {
      throw CommandError("A slide can replay. Use spin with a fixed field instead of draw.")
    }
    if addon.manifest.isWheel && name == "spin" {
      let wheel = try Wheel(self["fill"]?.values["entries"])
      function.parameters["field"]?.maximum = Double(wheel.entries.count)
    }
    let refilling = addon.manifest.isWheel && name == "fill"
    var next = try function.values(values, keeping: refilling ? [:] : call.values)
    if refilling {
      next["entries"] = try Wheel(next["entries"]).text
      if var spin = self["spin"]?.values {
        spin["field"] = .number(1)
        self["spin"]?.reset(spin)
      }
    }
    call.play(next)
    if let last = visible?[name] { call.follow(last) }
    self[name] = call
  }

  /// Show the values of an earlier state without playing its calls again. One of them may continue what another has
  /// started, so all of them rest if anything has changed.
  package mutating func settle(after visible: Self) {
    guard self != visible else { return }
    for (name, call) in self where visible[name] != nil {
      self[name]?.reset(call.values, after: visible[name])
    }
  }

  /// The calls for another version of the add-on. Values that no longer fit start again.
  package func carried(to addon: Addon) -> Self {
    var next = Self(of: addon)
    for (name, function) in addon.manifest.functions {
      if let call = self[name], function.accepts(call.values), function.accepts(call.previous) {
        next[name] = call
      }
    }
    if addon.manifest.isWheel { next.checkWheel(of: addon) }
    return next
  }
}
