import Metal
import MetalBridge
import VTSession

/// Confine rendering and all terminal access to a single serial executor.
public final class GhosttyRenderer {
  public let cellWidth: Int
  public let cellHeight: Int
  private let renderer: HyprMetal
  private var borrowed = false

  public init(
    scale: Double = 1, initial: Terminal? = nil, transparentBackground: Bool = false,
    fontSize: Int = 16, fontFamily: String = ""
  ) throws {
    let terminal = try initial ?? Terminal()
    var cell = HyprCell()
    guard (8...48).contains(fontSize), fontFamily.utf8.count <= 256, !fontFamily.utf8.contains(0),
      (1...4).contains(scale), let dpi = UInt16(exactly: (scale * 72).rounded()),
      let handle = terminal.withHandle({
        hypr_metal_create_font_surface(
          $0, dpi, UInt16(fontSize), fontFamily, transparentBackground, &cell)
      })
    else { throw RenderError.initialization }
    renderer = handle
    cellWidth = Int(cell.width)
    cellHeight = Int(cell.height)
  }

  deinit { hypr_metal_free(renderer) }

  /// Complete all GPU reads before returning. Ghostty may reuse the target on its next draw.
  public func draw<T>(_ terminal: Terminal, consume: (MTLTexture) throws -> T) throws -> T {
    guard !borrowed else { throw RenderError.inUse }
    borrowed = true
    defer { borrowed = false }
    guard let pointer = terminal.withHandle({ hypr_metal_draw(renderer, $0) }),
      let texture = Unmanaged<AnyObject>.fromOpaque(pointer).takeUnretainedValue() as? MTLTexture,
      texture.storageMode == .shared, texture.pixelFormat == .bgra8Unorm, texture.iosurface != nil
    else { throw RenderError.texture }
    return try consume(texture)
  }

  private enum RenderError: Error {
    case initialization
    case inUse
    case texture
  }
}
