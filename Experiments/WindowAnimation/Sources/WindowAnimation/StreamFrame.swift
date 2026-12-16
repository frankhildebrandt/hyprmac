import ScreenCaptureKit

struct StreamFrame {
  private(set) var buffer: CVPixelBuffer?
  private(set) var time: Double = 0

  mutating func update(_ status: SCFrameStatus, buffer: CVPixelBuffer?, time: Double) {
    if status == .idle { return }
    self.buffer = status == .complete || status == .started ? buffer : nil
    self.time = time
  }
}
