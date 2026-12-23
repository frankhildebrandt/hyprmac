import Foundation
import HyprIPC

/// Spoken words as mono samples of 16 bits, so that sentences can be joined without another encoding.
package struct Recording: Equatable, Sendable {
  let samples: Data
  let rate: Int

  var seconds: Double { Double(samples.count / 2) / Double(rate) }

  init(samples: Data, rate: Int) { (self.samples, self.rate) = (samples, rate) }

  /// Read a WAV file. Parts with other content are skipped.
  init(wav: Data) throws {
    var reader = Reader(rest: wav)
    guard reader.text() == "RIFF", reader.number(4) != nil, reader.text() == "WAVE" else {
      throw Self.damaged
    }
    var rate: Int?
    while let name = reader.text(), let length = reader.number(4) {
      switch name {
      case "fmt ": rate = try reader.take(length).map(Self.rate)
      case "data":
        guard let rate else { throw Self.damaged }
        let samples = reader.rest.prefix(length)
        self.init(samples: Data(samples.dropLast(samples.count % 2)), rate: rate)
        return
      default: _ = reader.take(length + length % 2)
      }
    }
    throw Self.damaged
  }

  private static let damaged = CommandError("The voice sent an unknown sound format")

  private static func rate(of format: Data) throws -> Int {
    var reader = Reader(rest: format)
    guard reader.number(2) == 1, reader.number(2) == 1, let rate = reader.number(4), rate > 0,
      reader.take(6) != nil, reader.number(2) == 16
    else { throw damaged }
    return rate
  }

  /// One after the other, with the same pause between them.
  static func joined(_ list: [Recording], pause: Double) -> Recording? {
    guard let rate = list.first?.rate, list.allSatisfy({ $0.rate == rate }) else { return nil }
    let silence = Data(count: 2 * Int((pause * Double(rate)).rounded()))
    return Recording(samples: Data(list.map(\.samples).joined(separator: silence)), rate: rate)
  }

  var wav: Data {
    func bytes(_ number: Int, _ count: Int) -> Data {
      Data((0..<count).map { UInt8(truncatingIfNeeded: number >> (8 * $0)) })
    }
    let format =
      bytes(1, 2) + bytes(1, 2) + bytes(rate, 4) + bytes(2 * rate, 4) + bytes(2, 2) + bytes(16, 2)
    return Data("RIFF".utf8) + bytes(36 + samples.count, 4) + Data("WAVEfmt ".utf8) + bytes(16, 4)
      + format + Data("data".utf8) + bytes(samples.count, 4) + samples
  }
}

/// Reads the parts of a file from its beginning.
private struct Reader {
  private(set) var rest: Data

  mutating func take(_ count: Int) -> Data? {
    guard rest.count >= count else { return nil }
    defer { rest = rest.dropFirst(count) }
    return rest.prefix(count)
  }

  mutating func number(_ count: Int) -> Int? {
    take(count)?.reversed().reduce(0) { $0 << 8 | Int($1) }
  }

  mutating func text() -> String? { take(4).map { String(decoding: $0, as: UTF8.self) } }
}
