import ScreenCaptureKit
import Testing

@testable import WindowAnimation

@Test func idleKeepsTheLastCompleteImage() throws {
  let buffer = try makeBuffer()
  var frame = StreamFrame()
  frame.update(.complete, buffer: buffer, time: 12)
  frame.update(.idle, buffer: nil, time: 18)
  #expect(frame.buffer === buffer)
  #expect(frame.time == 12)
}

@Test(arguments: [SCFrameStatus.suspended, .blank, .stopped])
func interruptedCaptureDropsTheImage(_ status: SCFrameStatus) throws {
  let buffer = try makeBuffer()
  var frame = StreamFrame()
  frame.update(.complete, buffer: buffer, time: 12)
  frame.update(status, buffer: buffer, time: 18)
  #expect(frame.buffer == nil)
}

private func makeBuffer() throws -> CVPixelBuffer {
  var pixel: CVPixelBuffer?
  CVPixelBufferCreate(nil, 8, 8, kCVPixelFormatType_32BGRA, nil, &pixel)
  return try #require(pixel)
}
