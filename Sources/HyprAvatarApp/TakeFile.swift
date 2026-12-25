import AVFoundation
import HyprIPC

/// Writes the cut-out pictures as a movie that MovieClip can read without another conversion.
struct TakeFile {
  private let writer: AVAssetWriter
  private let input: AVAssetWriterInput
  private let adaptor: AVAssetWriterInputPixelBufferAdaptor

  init(_ file: URL, _ size: CGSize) throws {
    writer = try AVAssetWriter(outputURL: file, fileType: .mp4)
    input = AVAssetWriterInput(mediaType: .video, outputSettings: Self.settings(size))
    input.expectsMediaDataInRealTime = false
    adaptor = AVAssetWriterInputPixelBufferAdaptor(
      assetWriterInput: input,
      sourcePixelBufferAttributes: [
        kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
        kCVPixelBufferWidthKey as String: size.width,
        kCVPixelBufferHeightKey as String: size.height,
      ])
    writer.add(input)
    guard writer.startWriting() else { throw incomplete }
    writer.startSession(atSourceTime: .zero)
  }

  /// Every second begins with a complete picture, so that the page can jump into the movie.
  private static func settings(_ size: CGSize) -> [String: Any] {
    [
      AVVideoCodecKey: AVVideoCodecType.h264,
      AVVideoWidthKey: size.width, AVVideoHeightKey: size.height,
      AVVideoCompressionPropertiesKey: [
        AVVideoAverageBitRateKey: max(200_000, 2.4 * size.width * size.height),
        AVVideoAllowFrameReorderingKey: false, AVVideoMaxKeyFrameIntervalDurationKey: 1,
      ],
      AVVideoColorPropertiesKey: [
        AVVideoColorPrimariesKey: AVVideoColorPrimaries_ITU_R_709_2,
        AVVideoTransferFunctionKey: AVVideoTransferFunction_ITU_R_709_2,
        AVVideoYCbCrMatrixKey: AVVideoYCbCrMatrix_ITU_R_709_2,
      ],
    ]
  }

  /// An empty picture that fits into the movie.
  func blank() throws -> CVPixelBuffer {
    var picture: CVPixelBuffer?
    if let pool = adaptor.pixelBufferPool {
      CVPixelBufferPoolCreatePixelBuffer(nil, pool, &picture)
    }
    guard let picture else { throw incomplete }
    return picture
  }

  func add(_ picture: CVPixelBuffer, at time: CMTime) async throws {
    while !input.isReadyForMoreMediaData {
      guard writer.status == .writing else { throw incomplete }
      try await Task.sleep(for: .milliseconds(1))
    }
    guard adaptor.append(picture, withPresentationTime: time) else { throw incomplete }
  }

  func finish() async throws {
    input.markAsFinished()
    await writer.finishWriting()
    guard writer.status == .completed else { throw incomplete }
  }

  func cancel() { writer.cancelWriting() }

  private var incomplete: any Error { writer.error ?? CommandError("The recording is incomplete") }
}
