struct CornerActivity {
  private var lastChange: Double?
  private var previous: [UInt32]?

  mutating func receive(_ pixels: [UInt32], at time: Double) -> Bool {
    if let previous, previous.count == pixels.count,
      zip(previous, pixels).allSatisfy({ Self.similar($0, $1) })
    {
      return false
    }
    previous = pixels
    lastChange = time
    return true
  }

  func shouldPause(at time: Double) -> Bool {
    guard let lastChange else { return false }
    return time - lastChange >= 0.5
  }

  private static func similar(_ a: UInt32, _ b: UInt32) -> Bool {
    for shift in [0, 8, 16, 24] {
      if abs(Int((a >> shift) & 255) - Int((b >> shift) & 255)) > 2 { return false }
    }
    return true
  }
}
