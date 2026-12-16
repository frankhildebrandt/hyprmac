import ScreenCaptureKit
import VideoToolbox

/// The output queue is the main queue. Retain one surface per window until a newer frame arrives.
@MainActor
final class WindowStream: NSObject, @preconcurrency SCStreamOutput, SCStreamDelegate {
  enum Failure: Error {
    case unavailable, stopped, conversion
  }

  private var stream: SCStream?
  private(set) var frame = StreamFrame()
  private(set) var count = 0
  private(set) var failed = false
  var onFrame: ((WindowStream) -> Void)?

  func start(_ filter: SCContentFilter) async throws {
    let config = try SnapshotCapture.configuration(for: filter)
    config.minimumFrameInterval = CMTime(value: 1, timescale: 30)
    config.scalesToFit = true
    config.preservesAspectRatio = false
    try await start(filter, configuration: config)
  }

  func start(_ filter: SCContentFilter, configuration config: SCStreamConfiguration) async throws {
    config.pixelFormat = kCVPixelFormatType_32BGRA
    config.queueDepth = 3
    let stream = SCStream(filter: filter, configuration: config, delegate: self)
    try stream.addStreamOutput(self, type: .screen, sampleHandlerQueue: .main)
    self.stream = stream
    try await stream.startCapture()
  }

  func stop() async {
    guard let stream else { return }
    self.stream = nil
    try? stream.removeStreamOutput(self, type: .screen)
    try? await stream.stopCapture()
    frame = StreamFrame()
  }

  nonisolated func stream(_ stream: SCStream, didStopWithError error: any Error) {
    Task { @MainActor in
      failed = true
      frame = StreamFrame()
    }
  }

  func stream(
    _ stream: SCStream, didOutputSampleBuffer sample: CMSampleBuffer, of type: SCStreamOutputType
  ) {
    guard stream === self.stream, !failed, type == .screen, sample.isValid,
      let attachments = CMSampleBufferGetSampleAttachmentsArray(sample, createIfNecessary: false)
        as? [[SCStreamFrameInfo: Any]],
      let info = attachments.first, let raw = info[.status] as? Int,
      let status = SCFrameStatus(rawValue: raw)
    else { return }
    let time =
      (info[.displayTime] as? UInt64).map { CMClockMakeHostTimeFromSystemUnits($0).seconds }
      ?? sample.presentationTimeStamp.seconds
    frame.update(status, buffer: sample.imageBuffer, time: time)
    if status != .idle && frame.buffer != nil {
      count += 1
      onFrame?(self)
    }
  }

  func image() throws -> CGImage {
    guard !failed, let buffer = frame.buffer else { throw Failure.unavailable }
    return try Self.image(from: buffer)
  }

  static func image(from buffer: CVPixelBuffer) throws -> CGImage {
    var image: CGImage?
    guard VTCreateCGImageFromCVPixelBuffer(buffer, options: nil, imageOut: &image) == noErr,
      let image
    else { throw Failure.conversion }
    return image
  }
}
