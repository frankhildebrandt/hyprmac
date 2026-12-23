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

  var rate: Int { parts.first?.recording.rate ?? Self.usualRate }

  /// A new sound cuts off the last one, a missing one only stops it.
  mutating func play(_ recording: Recording?, at seconds: Double) {
    if let last = parts.last {
      parts[parts.count - 1].recording = last.recording.prefix(seconds - last.start)
    }
    if let recording { parts.append(Part(start: seconds, recording: recording)) }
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
}
