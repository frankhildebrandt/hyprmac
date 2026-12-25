import Foundation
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
  /// The space around its mark, as soon as the stage has measured it.
  private var box: Box?
  /// Nobody has chosen a position, so it gets a free one as soon as its size is known, and makes way for a display.
  package fileprivate(set) var isLoose: Bool?
  /// A restored scene shows the final position, so it never restores a running spin.
  private var spin: Range<Date>?
  private enum CodingKeys: CodingKey {
    case id, addon, source, x, y, z, yaw, scale, calls, box, isLoose
  }

  package init(id: String, addon: Addon) {
    self.id = id
    self.addon = addon.manifest.id
    source = addon.source
    calls = AddonCalls(of: addon)
    isLoose = true
  }

  /// The space that it takes on the stage.
  package var body: Box? { box?.placed(x: x, y: y, z: z, yaw: yaw, scale: scale) }

  /// Remember its size. The answer tells whether it still needs its first spot.
  package mutating func measure(_ size: Box) -> Bool {
    defer { box = size }
    return box == nil && isLoose == true
  }

  /// Move to a free spot, unless somebody has chosen the position.
  package mutating func move(to spot: FreeSpot) {
    guard isLoose == true, let box else { return }
    (x, z) = spot.mark(for: box.placed(x: 0, y: y, z: 0, yaw: yaw, scale: scale))
  }

  /// The size of another copy that the stage has already measured.
  package func size(of source: String) -> Box? { self.source == source ? box : nil }

  /// The same number on another list would announce a different winner.
  package mutating func keepSpin(from visible: Prop) {
    guard addon == visible.addon, calls["fill"]?.values == visible.calls["fill"]?.values else {
      return
    }
    calls["spin"] = visible.calls["spin"]
    spin = visible.spin
  }

  /// Restoring an old target must not play it again or interrupt an unchanged live spin.
  package mutating func settle(after visible: Prop?, of addon: Addon, exceptAt now: Date?) {
    guard addon.manifest.isWheel, let call = calls["spin"] else { return }
    if call == visible?.calls["spin"], spin?.upperBound == visible?.spin?.upperBound { return }
    if let now, spin?.lowerBound == now { return }
    calls["spin"]?.reset(call.values, after: visible?.calls["spin"])
    spin = nil
  }

  /// Skipped slides can predate an active spin. An expired spin must not start blocking again.
  package mutating func replay(from start: Date, until now: Date) {
    guard let spin, spin.contains(now) else {
      self.spin = nil
      return
    }
    self.spin = min(spin.lowerBound, start)..<spin.upperBound
  }

  func requireIdle(at now: Date?) throws {
    if let now, spin?.contains(now) == true {
      throw CommandError("Wheel \(id) is busy. Wait for the 4-second spin to finish.")
    }
  }

  /// A command applied without a clock reconstructs an earlier scene. Allow for fractional slide steps.
  package mutating func call(
    _ name: String, _ values: String, of addon: Addon, at now: Date? = nil,
    after visible: Prop? = nil
  ) throws {
    let movesWheel = addon.manifest.isWheel && (name == "spin" || name == "fill")
    if movesWheel { try requireIdle(at: now) }
    try calls.play(name, values, of: addon)
    if movesWheel {
      if name == "spin", let previous = visible?.calls["spin"] { calls["spin"]?.follow(previous) }
      spin = name == "spin" ? now.map { $0..<$0.addingTimeInterval(4 - 0.000_001) } : nil
    }
  }

  /// The same prop with another version of the add-on. Values that no longer fit start again. A bundled add-on keeps
  /// its address in a newer app, so the values of a saved scene also tell whether anything has changed.
  package func updated(to addon: Addon) -> Prop {
    let calls = calls.carried(to: addon)
    guard addon.source != source || calls != self.calls else { return self }
    var next = Prop(id: id, addon: addon)
    for field in Self.numbers { next[keyPath: field.path] = self[keyPath: field.path] }
    next.calls = calls
    next.isLoose = isLoose
    return next
  }
}

/// A partial change to one prop. The ID alone places a prop of the same name.
package struct PropPatch {
  package let id: String
  package let addon: String?
  private let numbers: Message

  package init(_ json: String) throws {
    var fields = try ObjectFields(ObjectFields.decode(json), in: "prop")
    guard let id = fields.take("id") as? String,
      ScenePatch.matches(id, ScenePatch.idPattern)
    else { throw CommandError("Every prop needs an ID of letters, digits, _ or -") }
    self.id = id
    addon = try fields.text("addon", limit: 48)
    try fields.finish(others: ScenePatch.names(in: Self.schema))
    numbers = fields.rest
  }

  package func applied(to prop: Prop) throws -> Prop {
    guard addon == nil || addon == prop.addon else {
      throw CommandError(
        "\(id) already uses \(prop.addon). Remove it first or choose another ID.",
        reason: "Two props have the same ID")
    }
    var prop = prop
    try Prop.numbers.write(numbers, to: &prop, owner: "prop")
    if numbers["x"] != nil || numbers["z"] != nil { prop.isLoose = nil }
    return prop
  }
}
