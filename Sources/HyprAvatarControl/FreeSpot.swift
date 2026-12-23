/// Finds the place for a new prop: near the figure, with some air around it and not hidden behind others.
package struct FreeSpot {
  private let taken: [Box]
  private let space: RoomSpace
  /// The mark of the figure.
  private let x: Double

  package init(beside x: Double, in space: RoomSpace?, taken: [Box]) {
    (self.x, self.space, self.taken) = (x, space ?? RoomSpace(), taken)
  }

  private static let air = 0.12
  private static let depths = [0, -0.4, -0.8, -1.2, -1.6, -2, -2.4]

  /// The best place for a box around its mark. Without a free one it is the place with the least contact.
  package func mark(for box: Box) -> (x: Double, z: Double) {
    let places = Self.depths.flatMap { depth in
      stride(from: space.minX, through: space.maxX, by: 0.1).map { (x: $0, z: depth) }
    }
    let costs = places.map { place in
      cost(of: box.placed(x: place.x, y: 0, z: place.z, yaw: 0, scale: 1))
    }
    let best = costs.indices.min { costs[$0] < costs[$1] }
    return best.map { places[$0] } ?? space.nearest(x: x, z: 0)
  }

  /// Contact counts far more than walls, walls more than being hidden, and that more than the way. Of two equal places it is the right one.
  private func cost(of box: Box) -> Double {
    let wide = Box(
      x: box.x.lowerBound - Self.air...box.x.upperBound + Self.air, y: box.y,
      z: box.z.lowerBound - Self.air...box.z.upperBound + Self.air)
    let contact = taken.filter(wide.overlaps).reduce(0) { $0 + wide.sharedGround(with: $1) }
    let inside = Box.shared(box.x, space.minX...space.maxX)
    let outside =
      (box.x.upperBound - box.x.lowerBound) - inside + max(0, space.minZ - box.z.lowerBound)
    let hidden = taken.reduce(0) { $0 + Box.shared(box.x, $1.x) }
    let middle = (box.x.lowerBound + box.x.upperBound) / 2
    let left = middle < x ? 0.05 : 0
    return 1000 * contact + 50 * outside + 3 * hidden + abs(middle - x) + left - box.z.upperBound
  }
}
