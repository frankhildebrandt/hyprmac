import Foundation
import HyprIPC

/// Spoken words as mono samples of 16 bits, so that sentences can be joined without another encoding.
struct Recording: Equatable, Sendable {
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
    var format: (channels: Int, rate: Int)?
    while let name = reader.text(), let length = reader.number(4) {
      switch name {
      case "fmt ": format = try reader.take(length).map(Self.format)
      case "data":
        guard let format else { throw Self.damaged }
        let samples = Data(reader.rest.prefix(length))
        self.init(
          samples: format.channels == 2 ? Self.mixed(samples) : samples.dropLast(samples.count % 2),
          rate: format.rate)
        return
      default: _ = reader.take(length + length % 2)
      }
    }
    throw Self.damaged
  }

  private static let damaged = CommandError("The voice sent an unknown sound format")

  /// The mean of both channels.
  private static func mixed(_ stereo: Data) -> Data {
    stereo.withUnsafeBytes { bytes in
      let samples = (0..<bytes.count / 4).map { frame in
        let sides = [4 * frame, 4 * frame + 2].map {
          Int(Int16(littleEndian: bytes.loadUnaligned(fromByteOffset: $0, as: Int16.self)))
        }
        return Int16((sides[0] + sides[1]) / 2).littleEndian
      }
      return samples.withUnsafeBytes { Data($0) }
    }
  }

  private static func format(of format: Data) throws -> (channels: Int, rate: Int) {
    var reader = Reader(rest: format)
    guard reader.number(2) == 1, let channels = reader.number(2), 1...2 ~= channels,
      let rate = reader.number(4), rate > 0,
      reader.take(6) != nil, reader.number(2) == 16
    else { throw damaged }
    return (channels, rate)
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
