import Metal

public struct Frame: Equatable, CustomStringConvertible {
  package let width: Int
  package let height: Int
  let cellWidth: Int
  let cellHeight: Int
  let device: String
  private let pixels: [UInt32]

  public var description: String { "\(width)×\(height) BGRA8, \(pixels.count) pixels" }

  init(texture: MTLTexture, columns: Int, rows: Int) {
    device = texture.device.name
    width = texture.width
    height = texture.height
    cellWidth = width / columns
    cellHeight = height / rows
    var buffer = [UInt32](repeating: 0, count: texture.width * texture.height)
    texture.getBytes(
      &buffer, bytesPerRow: texture.width * 4,
      from: MTLRegionMake2D(0, 0, texture.width, texture.height), mipmapLevel: 0)
    pixels = buffer
  }

  /// Return BGRA8 texels as 0xAARRGGBB on little-endian Apple Silicon.
  public func cell(_ x: Int, _ y: Int) -> [UInt32] {
    var values = [UInt32]()
    for row in 0..<cellHeight {
      let start = (y * cellHeight + row) * width + x * cellWidth
      values.append(contentsOf: pixels[start..<(start + cellWidth)])
    }
    return values
  }
}
