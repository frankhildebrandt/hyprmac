/// Where the person is in the picture of a recording, in shares of its width and height from the upper left corner.
struct TakeOutline: Codable, Equatable {
  /// How opaque every point of a small picture is, row by row from the top.
  struct Matte {
    let width: Int
    let values: [UInt8]
  }

  let top: Double
  let bottom: Double
  /// The middle of the head.
  let center: Double
  /// A desk hides where the person ends. Whoever can be seen down to the feet needs none.
  let hasDesk: Bool

  /// The usual place in several pictures. Nil if nobody can be seen in any of them.
  init?(_ mattes: [Matte]) {
    let seen = mattes.compactMap(Silhouette.init)
    guard !seen.isEmpty else { return nil }
    (top, bottom) = (seen.map(\.top).median, seen.map(\.bottom).median)
    center = seen.map(\.center).median
    hasDesk = bottom == 1 || seen.map(\.slenderness).median < Silhouette.standing
  }
}

/// The person in a single picture.
private struct Silhouette {
  /// Standing people are at least so many times taller than their usual width. For a bust it is less than two.
  static let standing = 2.8

  let top: Double
  let bottom: Double
  let center: Double
  let slenderness: Double

  init?(_ matte: TakeOutline.Matte) {
    let least = max(1, matte.width / 48)
    let rows = matte.values.indices.filter { matte.values[$0] > 127 }
      .reduce(into: [Int: [Int]]()) { $0[$1 / matte.width, default: []].append($1 % matte.width) }
      .filter { $0.value.count >= least }
    guard let first = rows.keys.min(), let last = rows.keys.max() else { return nil }
    let (tall, height) = (Double(last + 1 - first), Double(matte.values.count / matte.width))
    let head = rows.filter { Double($0.key - first) < tall / 5 }.values.joined()
    (top, bottom) = (Double(first) / height, Double(last + 1) / height)
    center = (Double(head.reduce(0, +)) / Double(head.count) + 0.5) / Double(matte.width)
    slenderness = tall / rows.values.map { Double($0.count) }.median
  }
}

extension [Double] {
  /// The value in the middle. The list must not be empty.
  fileprivate var median: Double { sorted()[count / 2] }
}
