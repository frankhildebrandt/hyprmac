import AVFoundation
import HyprIPC

/// Reads the pictures of a recording upright, in the usual colours and in even steps of time.
struct TakeSource {
  /// The page keeps the whole recording in memory.
  static let longest = 300.0
  private static let mostPictures = CMTime(value: 1, timescale: 30)

  let seconds: Double
  let size: CGSize
  private let reader: AVAssetReader
  private let output: AVAssetReaderVideoCompositionOutput

  init(_ movie: URL) async throws {
    let asset = AVURLAsset(url: movie)
    let tracks = try await asset.loadTracks(withMediaType: .video)
    guard !tracks.isEmpty else { throw CommandError("There is no picture in \(movie.path)") }
    seconds = try await asset.load(.duration).seconds
    guard seconds <= Self.longest else {
      throw CommandError(
        "The recording is \(Int(seconds / 60) + 1) minutes long. Up to \(Int(Self.longest / 60)) minutes are possible."
      )
    }
    var composition = try await AVVideoComposition.Configuration(for: asset)
    composition.sourceTrackIDForFrameTiming = kCMPersistentTrackID_Invalid
    composition.frameDuration = max(composition.frameDuration, Self.mostPictures)
    composition.colorPrimaries = AVVideoColorPrimaries_ITU_R_709_2
    composition.colorTransferFunction = AVVideoTransferFunction_ITU_R_709_2
    composition.colorYCbCrMatrix = AVVideoYCbCrMatrix_ITU_R_709_2
    size = Self.fullHD(composition.renderSize)
    output = AVAssetReaderVideoCompositionOutput(
      videoTracks: tracks,
      videoSettings: [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA])
    output.videoComposition = AVVideoComposition(configuration: composition)
    reader = try AVAssetReader(asset: asset)
    reader.add(output)
    guard reader.startReading() else { throw reader.error ?? CocoaError(.fileReadCorruptFile) }
  }

  /// Nothing is enlarged. The compression needs even sides.
  private static func fullHD(_ size: CGSize) -> CGSize {
    let (long, short) = (max(size.width, size.height), min(size.width, size.height))
    let scale = min(1, 1920 / long, 1080 / short)
    func even(_ side: Double) -> Double { max(2, 2 * (side * scale / 2).rounded()) }
    return CGSize(width: even(size.width), height: even(size.height))
  }

  /// The next picture, or nil at the end.
  func next() throws -> (picture: CVPixelBuffer, time: CMTime)? {
    while let sample = output.copyNextSampleBuffer() {
      if let picture = sample.imageBuffer { return (picture, sample.presentationTimeStamp) }
    }
    guard reader.status == .completed else {
      throw reader.error ?? CocoaError(.fileReadCorruptFile)
    }
    return nil
  }
}
