import ScreenCaptureKit

/// The output queue and frame consumer both run on the main actor.
@MainActor
final class WindowStream: NSObject, @preconcurrency SCStreamOutput, SCStreamDelegate {
  private var stream: SCStream?
  private(set) var frame: StreamFrame
  private(set) var failed = false

  init(onLoss: @escaping () -> Void) {
    frame = StreamFrame(onLoss: onLoss)
  }

  func start(_ window: SCWindow?) {
    guard let window else { return fail() }
    let filter = SCContentFilter(desktopIndependentWindow: window)
    let scale = CGFloat(filter.pointPixelScale)
    let config = SCStreamConfiguration()
    config.width = Int((filter.contentRect.width * scale).rounded())
    config.height = Int((filter.contentRect.height * scale).rounded())
    guard config.width > 0, config.height > 0 else { return fail() }
    config.pixelFormat = kCVPixelFormatType_32BGRA
    config.showsCursor = false
    config.ignoreShadowsSingleWindow = true
    config.includeChildWindows = false
    config.capturesAudio = false
    config.captureMicrophone = false
    config.queueDepth = 3
    config.minimumFrameInterval = CMTime(value: 1, timescale: 30)
    config.scalesToFit = true
    config.preservesAspectRatio = false

    let stream = SCStream(filter: filter, configuration: config, delegate: self)
    do {
      try stream.addStreamOutput(self, type: .screen, sampleHandlerQueue: .main)
    } catch { return fail() }
    self.stream = stream
    Task {
      guard self.stream === stream else { return }
      do {
        try await stream.startCapture()
        if self.stream !== stream { try? await stream.stopCapture() }
      } catch {
        if self.stream === stream { fail() }
      }
    }
  }

  func stop() {
    frame.update(.stopped, buffer: nil)
    guard let stream else { return }
    self.stream = nil
    try? stream.removeStreamOutput(self, type: .screen)
    stream.stopCapture(completionHandler: nil)
  }

  private func fail() {
    failed = true
    stop()
  }

  nonisolated func stream(_ stream: SCStream, didStopWithError error: any Error) {
    Task { @MainActor [weak self] in self?.fail() }
  }

  func stream(
    _ stream: SCStream, didOutputSampleBuffer sample: CMSampleBuffer, of type: SCStreamOutputType
  ) {
    guard self.stream === stream, type == .screen else { return }
    guard sample.isValid,
      let attachments = CMSampleBufferGetSampleAttachmentsArray(sample, createIfNecessary: false)
        as? [[SCStreamFrameInfo: Any]],
      let raw = attachments.first?[.status] as? Int, let status = SCFrameStatus(rawValue: raw)
    else {
      frame.update(.blank, buffer: nil)
      return
    }
    frame.update(status, buffer: sample.imageBuffer)
  }
}
