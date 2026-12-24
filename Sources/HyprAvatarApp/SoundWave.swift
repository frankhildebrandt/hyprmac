import AVFAudio
import Accelerate
import HyprIPC
import UniformTypeIdentifiers

/// The loudness of a sound file over its time, for a drawing. The loudest part has the level 1.
struct SoundWave: Codable, Sendable {
  static let count = 240

  let seconds: Double
  let levels: [Double]

  static func isSound(_ path: String) -> Bool {
    UTType(filenameExtension: URL(filePath: path).pathExtension)?.conforms(to: .audio) == true
  }

  init(_ sound: URL) throws {
    let failure = CommandError("Cannot read a sound in " + sound.path)
    guard let file = try? AVAudioFile(forReading: sound), file.length > 0 else { throw failure }
    let format = file.processingFormat
    let most = AVAudioFrameCount(file.length / Int64(Self.count) + 1)
    guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: most) else {
      throw failure
    }
    let loudness = try (1...Int64(Self.count)).map { part in
      try Self.loudness(of: file, until: file.length * part / Int64(Self.count), buffer)
    }
    let loudest = loudness.max() ?? 0
    seconds = Double(file.length) / format.sampleRate
    levels = loudness.map { loudest > 0 ? ($0 / loudest * 1000).rounded() / 1000 : 0 }
  }

  /// The mean over all channels from the current place to the end of a part.
  private static func loudness(
    of file: AVAudioFile, until end: Int64, _ buffer: AVAudioPCMBuffer
  ) throws -> Double {
    var (power, frames) = (0.0, 0.0)
    while file.framePosition < end {
      try file.read(into: buffer, frameCount: AVAudioFrameCount(end - file.framePosition))
      guard buffer.frameLength > 0, let channels = buffer.floatChannelData else { break }
      let count = Int(buffer.frameLength)
      for channel in 0..<Int(buffer.format.channelCount) {
        let samples = UnsafeBufferPointer(start: channels[channel], count: count)
        power += Double(vDSP.sumOfSquares(samples)) / Double(buffer.format.channelCount)
      }
      frames += Double(count)
    }
    return frames > 0 ? (power / frames).squareRoot() : 0
  }
}
