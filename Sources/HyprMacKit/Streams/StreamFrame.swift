import ScreenCaptureKit
import VideoToolbox

struct StreamFrame {
  private var buffer: CVPixelBuffer?
  var ready: Bool { buffer != nil }

  mutating func update(_ status: SCFrameStatus, buffer: CVPixelBuffer?) {
    if status == .idle { return }
    self.buffer = status == .started || status == .complete ? buffer : nil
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
