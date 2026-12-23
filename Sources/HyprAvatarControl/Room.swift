/// One of up to three spotlights. Positions are in metres: right, up and towards the audience.
package struct Spot: Codable, Equatable, Sendable {
  package let id: String
  package var x = 1.5
  package var y = 3.5
  package var z = 1.5
  package var targetX = 0.0
  package var targetY = 1.0
  package var targetZ = 0.0
  package var intensity = 0.85
  package var angle = 32.0
  package var beam = 0.2
  package var color = "#ffffff"

  package init(id: String) { self.id = id }
}

/// The complete light and backdrop. The duration belongs to the change that led to this room.
package struct Room: Codable, Equatable, Sendable {
  package static let maxSpots = 3
  /// The backdrop that is the empty grid instead of a colour.
  package static let holodeck = "holodeck"

  package var ambient = 1.0
  package var backdrop = "#ffffff"
  package var spots: [Spot] = []
  package var duration = 1.0

  package init() {}
}
