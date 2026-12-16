import ScreenCaptureKit
import VideoToolbox

struct StreamFrame {
  private var buffer: CVPixelBuffer?
  private let onLoss: () -> Void
  var ready: Bool { buffer != nil }

  init(onLoss: @escaping () -> Void = {}) {
    self.onLoss = onLoss
  }

  mutating func update(_ status: SCFrameStatus, buffer: CVPixelBuffer?) {
    if status == .idle { return }
    let hadImage = ready
    self.buffer = status == .started || status == .complete ? buffer : nil
    if hadImage && !ready { onLoss() }
  }

  /// Convert on demand, once for the entire animation.
  var image: CGImage? {
    guard let buffer else { return nil }
    var image: CGImage?
    guard VTCreateCGImageFromCVPixelBuffer(buffer, options: nil, imageOut: &image) == noErr else {
      return nil
    }
    return image
  }
}
