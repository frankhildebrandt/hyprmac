import Foundation
import HyprAvatarControl

extension Recording {
  private static let step = 0.02
  /// Shorter silences also occur inside a word.
  private static let shortest = 0.12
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
