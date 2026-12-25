import Foundation
import HyprAvatarControl

extension Recording {
  private static let step = 0.02
  /// Shorter silences also occur inside a word.
  private static let shortest = 0.12
  /// Stays of the silence around the words, so that no sound is cut off.
  private static let margin = 0.05
  /// Quieter than this share of the loudest moment.
  private static let quiet = 0.02

  /// Where nobody speaks.
  var pauses: [Span] {
    let loudness = loudness
    let limit = (loudness.max() ?? 0) * Self.quiet
    let steps = loudness.indices.split { loudness[$0] >= limit }
    return steps.map {
      Span(start: Double($0.startIndex) * Self.step, end: Double($0.endIndex) * Self.step)
    }
    .filter { $0.end - $0.start >= Self.shortest }
  }

  /// The same words without the silence before and after them.
  var trimmed: Recording {
    let pauses = pauses
    let start = pauses.first.flatMap { $0.start == 0 ? $0.end - Self.margin : nil } ?? 0
    let end = pauses.last.flatMap { $0.end >= seconds ? $0.start + Self.margin : nil } ?? seconds
    guard start < end else { return self }
    let first = 2 * Int(start * Double(rate))
    return Recording(samples: Data(prefix(end).samples.dropFirst(first)), rate: rate)
  }

  /// The mean amplitude of every step.
  private var loudness: [Double] {
    let count = max(1, Int(Double(rate) * Self.step))
    return samples.withUnsafeBytes { bytes in
      stride(from: 0, to: bytes.count / 2, by: count).map { start in
        let part = start..<min(start + count, bytes.count / 2)
        let sum = part.reduce(0.0) {
          $0
            + abs(
              Double(
                Int16(littleEndian: bytes.loadUnaligned(fromByteOffset: 2 * $1, as: Int16.self))))
        }
        return sum / Double(part.count)
      }
    }
  }
}
