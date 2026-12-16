struct PixelDifference {
  private(set) var changed = 0
  private(set) var peak = 0

  /// Compare RGB channels of two equally sized RGBX buffers.
  init(reference: [UInt8], sample: [UInt8]) {
    precondition(reference.count == sample.count && sample.count.isMultiple(of: 4))
    for start in stride(from: 0, to: sample.count, by: 4) {
      var delta = 0
      for i in start..<(start + 3) {
        delta = max(delta, abs(Int(reference[i]) - Int(sample[i])))
      }
      if delta > 0 { changed += 1 }
      peak = max(peak, delta)
    }
  }
}
