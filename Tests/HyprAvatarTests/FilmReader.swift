import AVFoundation
import AppKit
import CoreImage

/// Reads a finished film like a player.
@MainActor struct FilmReader {
  let seconds: Double
  let size: CGSize
  private let asset: AVURLAsset
  private let video: AVAssetTrack
  private let audio: AVAssetTrack

  init(_ file: URL) async throws {
    asset = AVURLAsset(url: file)
    guard let video = try await asset.loadTracks(withMediaType: .video).first,
      let audio = try await asset.loadTracks(withMediaType: .audio).first
    else { throw CocoaError(.fileReadCorruptFile) }
    (self.video, self.audio) = (video, audio)
    seconds = try await asset.load(.duration).seconds
    size = try await video.load(.naturalSize)
  }

  private func buffers(_ track: AVAssetTrack, _ settings: [String: Any]?) throws -> [CMSampleBuffer]
  {
    let reader = try AVAssetReader(asset: asset)
    let output = AVAssetReaderTrackOutput(track: track, outputSettings: settings)
    reader.add(output)
    guard reader.startReading() else { throw CocoaError(.fileReadCorruptFile) }
    var buffers: [CMSampleBuffer] = []
    while let buffer = output.copyNextSampleBuffer() { buffers.append(buffer) }
    return buffers
  }

  /// The times at which the pictures appear.
  func times() throws -> [Double] {
    try buffers(video, nil).filter { $0.numSamples > 0 }.map(\.presentationTimeStamp.seconds)
  }

  /// The picture that a player shows at this time.
  func picture(at seconds: Double) async throws -> NSBitmapImageRep {
    let generator = AVAssetImageGenerator(asset: asset)
    generator.requestedTimeToleranceBefore = .zero
    generator.requestedTimeToleranceAfter = .zero
    let time = CMTime(seconds: seconds, preferredTimescale: 6000)
    return NSBitmapImageRep(cgImage: try await generator.image(at: time).image)
  }

  /// When the sound first becomes audible.
  func soundBegins() throws -> Double? {
    for buffer in try buffers(audio, Self.samples) {
      guard let bytes = try buffer.dataBuffer?.dataBytes() else { continue }
      let levels = bytes.withUnsafeBytes { Array($0.bindMemory(to: Int16.self)) }
      if let index = levels.firstIndex(where: { abs(Int($0)) > 1000 }) {
        return buffer.presentationTimeStamp.seconds + Double(index) / 48000
      }
    }
    return nil
  }

  private static var samples: [String: Any] {
    [
      AVFormatIDKey: kAudioFormatLinearPCM, AVLinearPCMBitDepthKey: 16,
      AVLinearPCMIsFloatKey: false, AVLinearPCMIsBigEndianKey: false, AVSampleRateKey: 48000,
      AVNumberOfChannelsKey: 1,
    ]
  }
}
