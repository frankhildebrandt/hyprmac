import ScreenCaptureKit
import Testing

@testable import HyprMacKit

private func buffer(width: Int) throws -> CVPixelBuffer {
  var pixel: CVPixelBuffer?
  CVPixelBufferCreate(nil, width, 8, kCVPixelFormatType_32BGRA, nil, &pixel)
  return try #require(pixel)
}

@Test func anIdleStreamKeepsOnlyTheLatestCompleteImage() throws {
  var frame = StreamFrame()
  #expect(frame.image == nil)
  frame.update(.started, buffer: try buffer(width: 8))
  #expect(frame.image?.width == 8)
  frame.update(.complete, buffer: try buffer(width: 12))
  frame.update(.idle, buffer: nil)
  #expect(frame.image?.width == 12)
}

@Test(arguments: [SCFrameStatus.suspended, .blank, .stopped])
func anInterruptedStreamCannotReplayThePreviousImage(_ status: SCFrameStatus) throws {
  var frame = StreamFrame()
  let pixels = try buffer(width: 8)
  frame.update(.complete, buffer: pixels)
  frame.update(status, buffer: pixels)
  #expect(frame.image == nil)
}

@Test @MainActor func lossOfAnImageWithdrawsItsActivePreviewExactlyOnce() throws {
  var losses = 0
  var frame = StreamFrame(onLoss: { losses += 1 })
  frame.update(.complete, buffer: try buffer(width: 8))
  frame.update(.idle, buffer: nil)
  #expect(losses == 0)
  frame.update(.blank, buffer: nil)
  frame.update(.suspended, buffer: nil)
  #expect(losses == 1)
  frame.update(.started, buffer: try buffer(width: 8))
  frame.update(.stopped, buffer: nil)
  #expect(losses == 2)
}
