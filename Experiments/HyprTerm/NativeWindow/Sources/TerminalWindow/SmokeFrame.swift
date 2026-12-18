import Metal
import VTSession

/// Only the synthetic fixture uses this GPU copy of its first three rows.
public struct SmokeFrame {
  private let texture: MTLTexture

  init(grid: Grid, target: MTLTexture, command: MTLCommandBuffer) throws {
    let width = Int(grid.columns) * grid.cellWidth
    let height = 3 * grid.cellHeight
    let descriptor = MTLTextureDescriptor.texture2DDescriptor(
      pixelFormat: .bgra8Unorm, width: width, height: height, mipmapped: false)
    descriptor.storageMode = .shared
    guard grid.rows >= 3, let copy = target.device.makeTexture(descriptor: descriptor),
      let blit = command.makeBlitCommandEncoder()
    else { throw Failure.invalid }
    blit.copy(
      from: target, sourceSlice: 0, sourceLevel: 0,
      sourceOrigin: .init(x: grid.left, y: grid.top, z: 0),
      sourceSize: .init(width: width, height: height, depth: 1), to: copy,
      destinationSlice: 0, destinationLevel: 0, destinationOrigin: .init())
    blit.endEncoding()
    texture = copy
  }

  /// Read back after presentation, outside the measured interval.
  func check(against reference: MTLTexture) throws {
    let width = texture.width
    let height = texture.height
    func pixels(_ source: MTLTexture) -> [UInt32] {
      var buffer = [UInt32](repeating: 0, count: width * height)
      source.getBytes(
        &buffer, bytesPerRow: width * 4,
        from: MTLRegionMake2D(0, 0, width, height), mipmapLevel: 0)
      return buffer
    }
    guard width == reference.width, height <= reference.height,
      pixels(texture) == pixels(reference)
    else { throw Failure.invalid }
  }
}
