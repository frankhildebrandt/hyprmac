import Foundation

/// Everything that is audible in a film, one recording after the other. Between them it is silent.
struct Soundtrack: Sendable {
  struct Part: Sendable {
    let start: Double
    fileprivate(set) var recording: Recording
  }

  /// Without any recording this rate is as good as another.
  static let usualRate = 24000
  private(set) var parts: [Part] = []

  /// The best one among the recordings, so that none of them loses anything.
  private(set) var rate = usualRate

  /// A new sound cuts off the last one, a missing one only stops it.
  mutating func play(_ recording: Recording?, at seconds: Double) {
    if let last = parts.last {
      parts[parts.count - 1].recording = last.recording.prefix(seconds - last.start)
    }
    guard let recording else { return }
    parts.append(Part(start: seconds, recording: recording))
    rate = parts.map(\.recording.rate).max() ?? rate
    for index in parts.indices {
      parts[index].recording = parts[index].recording.converted(to: rate)
    }
  }

  /// The samples from the first to the last of these numbers, each with 16 bits.
  func samples(_ range: Range<Int>) -> Data {
    var data = Data(count: 2 * range.count)
    for part in parts {
      let start = Int((part.start * Double(rate)).rounded())
      let samples = part.recording.samples
      let shared = range.clamped(to: start..<start + samples.count / 2)
      guard !shared.isEmpty else { continue }
      let source = samples.startIndex + 2 * (shared.lowerBound - start)
      let target = 2 * (shared.lowerBound - range.lowerBound)
      data.replaceSubrange(
        target..<target + 2 * shared.count, with: samples[source..<source + 2 * shared.count])
    }
    return data
  }
}

extension Recording {
  /// The beginning of this length.
  func prefix(_ seconds: Double) -> Recording {
    let count = 2 * Int((max(0, seconds) * Double(rate)).rounded())
    return Recording(samples: Data(samples.prefix(count)), rate: rate)
  }

  /// The rest from this second on.
  func suffix(from seconds: Double) -> Recording {
    let count = 2 * Int((max(0, seconds) * Double(rate)).rounded())
    return Recording(samples: Data(samples.dropFirst(count)), rate: rate)
  }

  /// The same sound with more or fewer samples in a second.
  func converted(to rate: Int) -> Recording {
    guard rate != self.rate, !samples.isEmpty else {
      return Recording(samples: samples, rate: rate)
    }
    let count = samples.count / 2
    let ratio = Double(self.rate) / Double(rate)
    let values = samples.withUnsafeBytes { bytes in
      (0..<Int((Double(count) / ratio).rounded())).map { index in
        func level(_ place: Int) -> Double {
          let offset = 2 * min(place, count - 1)
          return Double(
            Int16(littleEndian: bytes.loadUnaligned(fromByteOffset: offset, as: Int16.self)))
        }
        let place = Double(index) * ratio
        let (before, share) = (Int(place), place.truncatingRemainder(dividingBy: 1))
        return Int16(level(before) * (1 - share) + level(before + 1) * share).littleEndian
      }
    }
    return Recording(samples: values.withUnsafeBytes { Data($0) }, rate: rate)
  }
}
