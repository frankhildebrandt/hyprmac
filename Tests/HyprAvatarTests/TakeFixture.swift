import AVFoundation
import Foundation
import HyprAvatarControl
import HyprIPC
import Testing

@testable import HyprAvatarApp

/// A mask that finds a person in this part of every picture, in shares from the upper left corner.
func person(in area: CGRect) -> PersonMask {
  { picture in
    let (width, height) = (CVPixelBufferGetWidth(picture), CVPixelBufferGetHeight(picture))
    var mask: CVPixelBuffer?
    let surface = [kCVPixelBufferIOSurfacePropertiesKey: [:]] as CFDictionary
    CVPixelBufferCreate(nil, width, height, kCVPixelFormatType_OneComponent8, surface, &mask)
    guard let mask else { return nil }
    CVPixelBufferLockBaseAddress(mask, [])
    defer { CVPixelBufferUnlockBaseAddress(mask, []) }
    let stride = CVPixelBufferGetBytesPerRow(mask)
    let bytes = CVPixelBufferGetBaseAddress(mask)?.assumingMemoryBound(to: UInt8.self)
    for y in 0..<height {
      for x in 0..<width {
        let point = CGPoint(
          x: (Double(x) + 0.5) / Double(width), y: (Double(y) + 0.5) / Double(height))
        bytes?[y * stride + x] = area.contains(point) ? 255 : 0
      }
    }
    return mask
  }
}

/// Somebody at a table whose lower half is not in the picture.
let bust = CGRect(x: 0.25, y: 0.25, width: 0.25, height: 0.75)

extension RuntimeFixture {
  var take: Message? { try? runtime.execute(["avatar.status"])["take"] as? Message }

  /// Import a recording and wait until it is ready or has failed.
  func importTake(_ fields: Message) async throws -> Message {
    let reply = try runtime.execute(["avatar.take.import", Wire.encode(fields)])
    _ = await eventually { take?["state"] as? String != "running" }
    return reply
  }

  /// Put a file into the work folder and return its path.
  func file(_ name: String, _ content: Data) throws -> String {
    let file = environment.root.appending(path: "work/" + name)
    try FileManager.default.createDirectory(
      at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
    try content.write(to: file)
    return file.path
  }
}

/// The red and blue movie with a constant sound that begins later and lasts until its end.
func movieWithSound(from start: Double) async throws -> Data {
  let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
  try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
  defer { try? FileManager.default.removeItem(at: folder) }
  let (picture, sound) = (folder.appending(path: "a.mp4"), folder.appending(path: "a.wav"))
  try redThenBlue.write(to: picture)
  let samples = [Int16](repeating: 8000, count: Int((2 - start) * 24000))
  try Recording(samples: samples.withUnsafeBytes { Data($0) }, rate: 24000).wav.write(to: sound)
  let movie = AVMutableComposition()
  for (file, type, start) in [(picture, AVMediaType.video, 0), (sound, .audio, start)] {
    let asset = AVURLAsset(url: file)
    let track = try #require(try await asset.loadTracks(withMediaType: type).first)
    let target = movie.addMutableTrack(
      withMediaType: type, preferredTrackID: kCMPersistentTrackID_Invalid)
    try target?.insertTimeRange(
      try await track.load(.timeRange), of: track,
      at: CMTime(seconds: start, preferredTimescale: 24000))
  }
  let export = try #require(
    AVAssetExportSession(asset: movie, presetName: AVAssetExportPresetPassthrough))
  let file = folder.appending(path: "a.mov")
  try await export.export(to: file, as: .mov)
  return try Data(contentsOf: file)
}

/// Somebody says these words, each of them for a quarter of a second.
func hears(_ text: String, from start: Double = 0) -> TakeTools.Listener {
  { _, _ in
    text.split(separator: " ").enumerated().map { index, word in
      let time = start + 0.25 * Double(index)
      return HeardWord(text: " \(word)", span: Span(start: time, end: time + 0.25))
    }
  }
}

/// A stage with the figure "speaker", whose recording lasts two seconds.
@MainActor func stageWithSpeaker(_ hear: @escaping TakeTools.Listener) async throws
  -> RuntimeFixture
{
  let fixture = try RuntimeFixture(mask: person(in: bust), hear: hear)
  try fixture.runtime.start()
  let movie = try await fixture.file("speaker.mov", movieWithSound(from: 0.5))
  _ = try await fixture.importTake(["file": movie, "language": "de-DE"])
  try #require(fixture.take?["error"] == nil)
  return fixture
}
