import Foundation
import HyprIPC

/// A partial change to the room. It applies completely or not at all.
package struct ScenePatch {
  static let idPattern = "^[A-Za-z0-9][A-Za-z0-9_-]{0,47}$"
  static let colorPattern = "^#[0-9a-fA-F]{6}$"

  private let fields: Message

  package init(_ json: String) throws {
    guard json.utf8.count <= 16_384, let fields = try? Wire.decode(json) else {
      throw CommandError("Expected the scene as a JSON object of up to 16 KiB")
    }
    self.fields = fields
    try ObjectFields.expect(fields, only: Self.names(in: Self.schema), in: "scene")
    guard fields.keys.contains(where: { $0 != "duration" }) else {
      throw CommandError("Expected a change to the scene")
    }
  }

  /// The empty holodeck shows no photo either.
  package var clearsPhoto: Bool { fields["backdrop"] as? String == Room.holodeck }

  package func applied(to room: Room) throws -> Room {
    var next = room
    next.duration = 1
    try removeSpots(from: &next)
    for (name, value) in fields where name != "removeSpots" {
      if let field = Room.numbers.first(where: { $0.name == name }) {
        try field.write(value, to: &next)
      } else if name == "backdrop" {
        next.backdrop = value as? String == Room.holodeck ? Room.holodeck : try Self.color(value)
      } else if name == "spots" {
        try merge(value, into: &next)
      }
    }
    if fields["duration"] == nil && next.backdrop != room.backdrop { next.duration = 2.4 }
    return next
  }

  private func removeSpots(from room: inout Room) throws {
    guard let value = fields["removeSpots"] else { return }
    guard let ids = value as? [String], Set(ids).isSubset(of: room.spots.map(\.id)) else {
      throw CommandError("Expected IDs of existing spots in removeSpots")
    }
    room.spots.removeAll { ids.contains($0.id) }
  }

  /// Known IDs keep every value that the entry leaves out. New ones start with the defaults.
  private func merge(_ value: Any, into room: inout Room) throws {
    guard let entries = value as? [Message] else { throw CommandError("Expected a list of spots") }
    var seen = Set<String>()
    for entry in entries {
      guard let id = entry["id"] as? String, Self.matches(id, Self.idPattern) else {
        throw CommandError("Every spot needs an ID of letters, digits, _ or -")
      }
      guard seen.insert(id).inserted else { throw CommandError("Duplicate spot " + id) }
      let index = room.spots.firstIndex { $0.id == id }
      let spot = try Self.edit(index.map { room.spots[$0] } ?? Spot(id: id), with: entry)
      if let index { room.spots[index] = spot } else { room.spots.append(spot) }
    }
    guard room.spots.count <= Room.maxSpots else {
      throw CommandError("A room has at most \(Room.maxSpots) spots")
    }
  }

  private static func edit(_ spot: Spot, with entry: Message) throws -> Spot {
    var spot = spot
    let known = Spot.numbers.map(\.name) + ["id", "color"]
    try ObjectFields.expect(entry, only: known, in: "spots")
    for (name, value) in entry where name != "id" {
      if name == "color" {
        spot.color = try color(value)
      } else if let field = Spot.numbers.first(where: { $0.name == name }) {
        try field.write(value, to: &spot)
      }
    }
    guard [spot.x, spot.y, spot.z] != [spot.targetX, spot.targetY, spot.targetZ] else {
      throw CommandError("A spot and its target need different positions")
    }
    return spot
  }

  private static func color(_ value: Any) throws -> String {
    guard let text = value as? String, matches(text, colorPattern) else {
      throw CommandError("Expected a color like #1a2b3c")
    }
    return text.lowercased()
  }

  static func matches(_ text: String, _ pattern: String) -> Bool {
    text.range(of: pattern, options: .regularExpression) == text.startIndex..<text.endIndex
  }
}
