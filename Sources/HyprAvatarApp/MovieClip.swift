import AVFoundation
import HyprIPC
import Synchronization

/// The compressed frames of a movie without its container. The page decodes each one at its own time,
/// so that the same moment always shows the same picture, also without a window.
struct MovieClip: Sendable {
  struct Header: Codable, Sendable {
    struct Sample: Codable, Sendable {
      var time: Double
      let isKey: Bool
      let size: Int
    }

    let codec: String
    /// The setup of the decoder in base64.
    let description: String
    let width: Int
    let height: Int
    /// In the order in which they are decoded.
    var samples: [Sample]
    var seconds: Double
  }

  let header: Header
  let data: Data

  static func isMovie(_ path: String) -> Bool {
    UTType(filenameExtension: URL(filePath: path).pathExtension)?.conforms(to: .movie) == true
  }

  /// Blocks until the movie is read. Other formats than upright H.264 are converted first.
  init(_ movie: URL) throws {
    let result = Mutex<Result<MovieClip, any Error>?>(nil)
    let done = DispatchSemaphore(value: 0)
    Task.detached {
      let clip: Result<MovieClip, any Error>
      do { clip = .success(try await Self.read(movie)) } catch { clip = .failure(error) }
      result.withLock { $0 = clip }
      done.signal()
    }
    done.wait()
    guard case .success(let clip)? = result.withLock(\.self) else {
      throw CommandError("Cannot read a movie in " + movie.path)
    }
    self = clip
  }

  private init(header: Header, data: Data) { (self.header, self.data) = (header, data) }

  /// One line of JSON, then the frames.
  func write(to file: URL) throws {
    try (JSONEncoder().encode(header) + Data([10]) + data).write(to: file, options: .atomic)
  }

  private static func read(_ movie: URL) async throws -> MovieClip {
    let asset = AVURLAsset(url: movie)
    guard let track = try await asset.loadTracks(withMediaType: .video).first,
      let format = try await track.load(.formatDescriptions).first
    else { throw CocoaError(.fileReadCorruptFile) }
    let isUpright = try await track.load(.preferredTransform).isIdentity
    guard isUpright, format.mediaSubType == .h264, let setup = setup(of: format) else {
      return try await converted(asset)
    }
    return try clip(of: track, in: asset, format, setup)
  }

  /// The system turns the picture upright and reduces it to Full HD.
  private static func converted(_ asset: AVAsset) async throws -> MovieClip {
    let file = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString + ".mp4")
    defer { try? FileManager.default.removeItem(at: file) }
    guard
      let session = AVAssetExportSession(asset: asset, presetName: AVAssetExportPreset1920x1080)
    else { throw CocoaError(.fileReadCorruptFile) }
    try await session.export(to: file, as: .mp4)
    let result = AVURLAsset(url: file)
    guard let track = try await result.loadTracks(withMediaType: .video).first,
      let format = try await track.load(.formatDescriptions).first,
      try await track.load(.preferredTransform).isIdentity, let setup = setup(of: format)
    else { throw CocoaError(.fileReadCorruptFile) }
    return try clip(of: track, in: result, format, setup)
  }

  private static func setup(of format: CMFormatDescription) -> Data? {
    let key = kCMFormatDescriptionExtension_SampleDescriptionExtensionAtoms
    let atoms = CMFormatDescriptionGetExtension(format, extensionKey: key) as? [String: Any]
    return (atoms?["avcC"] as? Data).flatMap { $0.count > 4 ? $0 : nil }
  }

  private static func clip(
    of track: AVAssetTrack, in asset: AVAsset, _ format: CMFormatDescription, _ setup: Data
  ) throws -> MovieClip {
    let reader = try AVAssetReader(asset: asset)
    let output = AVAssetReaderTrackOutput(track: track, outputSettings: nil)
    reader.add(output)
    guard reader.startReading() else { throw CocoaError(.fileReadCorruptFile) }
    var samples: [Header.Sample] = []
    var data = Data()
    var end = 0.0
    while let buffer = output.copyNextSampleBuffer() {
      guard let bytes = try buffer.dataBuffer?.dataBytes(), !bytes.isEmpty else { continue }
      let time = buffer.presentationTimeStamp.seconds
      samples.append(.init(time: time, isKey: isKey(buffer), size: bytes.count))
      end = max(end, time + (buffer.duration.isNumeric ? buffer.duration.seconds : 0))
      data.append(bytes)
    }
    guard reader.status == .completed, let start = samples.map(\.time).min() else {
      throw CocoaError(.fileReadCorruptFile)
    }
    for index in samples.indices { samples[index].time -= start }
    let codec = "avc1." + setup.dropFirst().prefix(3).map { String(format: "%02x", $0) }.joined()
    let header = Header(
      codec: codec, description: setup.base64EncodedString(),
      width: Int(format.dimensions.width), height: Int(format.dimensions.height),
      samples: samples, seconds: end - start)
    return MovieClip(header: header, data: data)
  }

  private static func isKey(_ buffer: CMSampleBuffer) -> Bool {
    let all = CMSampleBufferGetSampleAttachmentsArray(buffer, createIfNecessary: false)
    let first = (all as? [[CFString: Any]])?.first
    return first?[kCMSampleAttachmentKey_NotSync] as? Bool != true
  }
}
