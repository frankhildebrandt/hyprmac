import Metal
import VTSession

/// Only the synthetic fixture captures the drawable, including the margins.
public struct SmokeFrame {
  private let texture: MTLTexture
  private let grid: Grid

  package init(grid: Grid, target: MTLTexture, command: MTLCommandBuffer) throws {
    let descriptor = MTLTextureDescriptor.texture2DDescriptor(
      pixelFormat: .bgra8Unorm, width: grid.width, height: grid.height, mipmapped: false)
    descriptor.storageMode = .shared
    guard grid.rows >= 3, target.width == grid.width, target.height == grid.height,
      let copy = target.device.makeTexture(descriptor: descriptor),
      let blit = command.makeBlitCommandEncoder()
    else { throw Failure.invalid }
    blit.copy(from: target, to: copy)
    blit.endEncoding()
    self.grid = grid
    texture = copy
  }

  /// Place the independently rendered cell grid on the expected background after presentation.
  func check(against reference: MTLTexture) throws {
    guard reference.width == Int(grid.columns) * grid.cellWidth,
      reference.height == Int(grid.rows) * grid.cellHeight
    else { throw Failure.invalid }
    let stride = grid.width * MemoryLayout<UInt32>.stride
    let background: UInt32 = 0xFF16_181D
    var expected = [UInt32](repeating: background, count: grid.width * grid.height)
    expected.withUnsafeMutableBufferPointer { buffer in
      let origin = grid.top * grid.width + grid.left
      reference.getBytes(
        buffer.baseAddress!.advanced(by: origin), bytesPerRow: stride,
        from: MTLRegionMake2D(0, 0, reference.width, reference.height), mipmapLevel: 0)
    }
    var actual = [UInt32](repeating: 0, count: expected.count)
    texture.getBytes(
      &actual, bytesPerRow: stride,
      from: MTLRegionMake2D(0, 0, grid.width, grid.height), mipmapLevel: 0)
    guard actual == expected, actual.contains(where: { $0 != background })
    else { throw Failure.invalid }
  }
}
