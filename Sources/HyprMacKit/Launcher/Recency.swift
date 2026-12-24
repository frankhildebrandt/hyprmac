import CoreGraphics

extension Array {
  /// Follow the window order on screen. The front window goes last, so the search starts with the
  /// one used before it.
  func byRecency(front: [CGWindowID], number: (Element) -> CGWindowID) -> [Element] {
    let ranks = Dictionary(uniqueKeysWithValues: zip(front, front.indices))
    let visible = filter { ranks[number($0)] != nil }
      .sorted { ranks[number($0)]! < ranks[number($1)]! }
    return visible.dropFirst() + filter { ranks[number($0)] == nil } + visible.prefix(1)
  }
}
