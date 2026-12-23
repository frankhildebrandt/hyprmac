import Foundation

/// The space that an object takes, in metres.
package struct Box: Codable, Equatable, Sendable {
  package private(set) var x: ClosedRange<Double>
  package private(set) var y: ClosedRange<Double>
  package private(set) var z: ClosedRange<Double>

  init(x: ClosedRange<Double>, y: ClosedRange<Double>, z: ClosedRange<Double>) {
    (self.x, self.y, self.z) = (x, y, z)
  }

  /// A body that stands on the floor or above it.
  package init(
    x: Double, y: Double, z: Double, width: Double, height: Double, depth: Double
  ) {
    self.init(
      x: x - width / 2...x + width / 2, y: y...y + height, z: z - depth / 2...z + depth / 2)
  }

  /// The least x, y and z, then the greatest ones, as the stage measures them.
  package init?(_ numbers: [Double]) {
    guard numbers.count == 6, numbers.allSatisfy({ abs($0) < 1000 }),
      zip(numbers, numbers.dropFirst(3)).allSatisfy({ $0 <= $1 })
    else { return nil }
    self.init(
      x: numbers[0]...numbers[3], y: numbers[1]...numbers[4], z: numbers[2]...numbers[5])
  }

  /// The box around this one when its object stands at another place, larger and turned.
  func placed(x: Double, y: Double, z: Double, yaw: Double, scale: Double) -> Box {
    let (sine, cosine) = (sin(yaw * .pi / 180), cos(yaw * .pi / 180))
    let corners = [self.x.lowerBound, self.x.upperBound].flatMap { x in
      [self.z.lowerBound, self.z.upperBound].map { z in
        (x: scale * (x * cosine + z * sine), z: scale * (z * cosine - x * sine))
      }
    }
    return Box(
      x: Self.range(corners.map { x + $0.x }),
      y: y + scale * self.y.lowerBound...y + scale * self.y.upperBound,
      z: Self.range(corners.map { z + $0.z }))
  }

  private static func range(_ values: [Double]) -> ClosedRange<Double> {
    (values.min() ?? 0)...(values.max() ?? 0)
  }

  /// Objects that only touch each other do not overlap.
  package func overlaps(_ other: Box) -> Bool {
    Self.shared(x, other.x) > 0 && Self.shared(y, other.y) > 0 && Self.shared(z, other.z) > 0
  }

  /// The common ground of both boxes in square metres.
  package func sharedGround(with other: Box) -> Double {
    Self.shared(x, other.x) * Self.shared(z, other.z)
  }

  /// The common length of two ranges.
  static func shared(_ a: ClosedRange<Double>, _ b: ClosedRange<Double>) -> Double {
    max(0, min(a.upperBound, b.upperBound) - max(a.lowerBound, b.lowerBound))
  }
}
