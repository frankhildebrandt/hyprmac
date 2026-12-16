enum StripeLag {
  /// Compare one period of a downward moving dark stripe in two top-to-bottom columns.
  static func pixels(live: [UInt8], overlay: [UInt8]) -> Int? {
    guard live.count == overlay.count, let current = edge(live), let delayed = edge(overlay)
    else { return nil }
    return (current - delayed + live.count) % live.count
  }

  private static func edge(_ column: [UInt8]) -> Int? {
    let edges = column.indices.filter { i in
      column[i] < 128 && column[(i + column.count - 1) % column.count] >= 128
    }
    return edges.count == 1 ? edges.first : nil
  }
}
