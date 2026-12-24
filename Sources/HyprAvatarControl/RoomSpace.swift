import HyprIPC

/// The part of a room that the figure and the camera can use, in metres.
package struct RoomSpace: Codable, Equatable, Sendable {
  package private(set) var minX = Floor.x.lowerBound
  package private(set) var maxX = Floor.x.upperBound
  package private(set) var minZ = Floor.z.lowerBound
  package private(set) var maxZ = Floor.z.upperBound
  /// The greatest distance between the camera and what it shows.
  package private(set) var cameraDistance = 40.0

  static let numbers = [
    NumberField("minX", \RoomSpace.minX, Floor.x), NumberField("maxX", \RoomSpace.maxX, Floor.x),
    NumberField("minZ", \RoomSpace.minZ, Floor.z), NumberField("maxZ", \RoomSpace.maxZ, Floor.z),
    NumberField("cameraDistance", \RoomSpace.cameraDistance, 1...40),
  ]

  package init() {}

  init(_ value: Any) throws {
    guard let fields = value as? Message else {
      throw CommandError("Expected space as an object")
    }
    try Self.numbers.write(fields, to: &self, owner: "space")
    guard minX < maxX, minZ < maxZ else {
      throw CommandError("Expected minX below maxX and minZ below maxZ in space")
    }
  }

  package func check(x: Double, z: Double) throws {
    for (name, value, least, most) in [("x", x, minX, maxX), ("z", z, minZ, maxZ)]
    where value < least || value > most {
      throw CommandError("This room allows \(name) from \(least) to \(most)")
    }
  }

  package func nearest(x: Double, z: Double) -> (x: Double, z: Double) {
    (min(max(x, minX), maxX), min(max(z, minZ), maxZ))
  }
}
