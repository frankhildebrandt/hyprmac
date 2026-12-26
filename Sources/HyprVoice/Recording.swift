import Foundation

package enum VoiceFailure: String, Error, Codable {
  case accessibility, protectedField, noTarget, microphone, tooLong, speechUnavailable,
    invalidAudio
  case missingModel, recognizer, key, service, groqLimit, timeout
}

package struct Recording: Sendable {
  package init(model: VoiceModel = .apple) {
    self.model = model
    remaining = Self.seconds * model.sampleRate * 2
  }
  static let sampleRate = 16_000
  static let seconds = 300
  private(set) var hasSignal = false
  private let model: VoiceModel
  private var remaining: Int
  private var pcm = Data()

  /// Retain the earlier samples, but only submit the recording if sound returns.
  mutating func beginNewSegment() {
    hasSignal = false
  }

  package mutating func append(_ bytes: Data) throws -> Double {
    guard !bytes.isEmpty, bytes.count.isMultiple(of: 2) else { throw VoiceFailure.invalidAudio }
    guard bytes.count <= remaining else { throw VoiceFailure.tooLong }
    remaining -= bytes.count
    var energy = 0.0
    bytes.withUnsafeBytes { buffer in
      for offset in stride(from: 0, to: buffer.count, by: 2) {
        let sample = Double(buffer.loadUnaligned(fromByteOffset: offset, as: Int16.self)) / 32768
        energy += sample * sample
      }
    }
    let rms = sqrt(energy / Double(bytes.count / 2))
    if rms > 0.001 { hasSignal = true }
    if model != .openaiLive { pcm.append(bytes) }
    return min(1, sqrt(rms * 4))
  }

  package var wave: Data {
    var file = Data("RIFF".utf8)
    func write<T: FixedWidthInteger>(_ n: T) {
      withUnsafeBytes(of: n.littleEndian) { file.append(contentsOf: $0) }
    }
    write(UInt32(36 + pcm.count))
    file.append(contentsOf: "WAVEfmt ".utf8)
    write(UInt32(16))
    write(UInt16(1))
    write(UInt16(1))
    write(UInt32(Self.sampleRate))
    write(UInt32(Self.sampleRate * 2))
    write(UInt16(2))
    write(UInt16(16))
    file.append(contentsOf: "data".utf8)
    write(UInt32(pcm.count))
    file.append(pcm)
    return file
  }
}
