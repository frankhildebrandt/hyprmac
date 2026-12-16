import CoreVideo

struct OverlayStrip {
  let left: Bool
  let width: Int
  let height: Int

  /// Compare just the BGRA pixels that will be shown through the corner mask.
  func pixels(in buffer: CVPixelBuffer) -> [UInt32]? {
    let rows = CVPixelBufferGetHeight(buffer)
    let columns = CVPixelBufferGetWidth(buffer)
    guard CVPixelBufferGetPixelFormatType(buffer) == kCVPixelFormatType_32BGRA,
      width > 0, width <= columns, height > 0, height <= rows,
      CVPixelBufferLockBaseAddress(buffer, .readOnly) == kCVReturnSuccess
    else { return nil }
    defer { CVPixelBufferUnlockBaseAddress(buffer, .readOnly) }
    guard let base = CVPixelBufferGetBaseAddress(buffer) else { return nil }
    let stride = CVPixelBufferGetBytesPerRow(buffer)
    let offset = left ? 0 : columns - width
    var result: [UInt32] = []
    result.reserveCapacity(width * height)
    for row in (rows - height)..<rows {
      let line = base.advanced(by: row * stride).assumingMemoryBound(to: UInt32.self)
      result.append(contentsOf: UnsafeBufferPointer(start: line + offset, count: width))
    }
    return result
  }
}
