import CoreGraphics
import Foundation
import Metal

/// Draw a fixed sample off the UI and PTY queues. No shell, session text or screen capture.
public actor AppearancePreview {
  private nonisolated let queue = DispatchSerialQueue(
    label: "HyprTerm.preview", qos: .userInitiated)
  public nonisolated var unownedExecutor: UnownedSerialExecutor { queue.asUnownedSerialExecutor() }

  public static let width = 464
  public static let height = 100
  private var surface: TerminalSurface?
  private var pipeline: BackgroundPipeline?

  public struct Image: Sendable {
    public let text: CGImage
    public let backdrop: CGImage
  }

  public init() {}

  public func render(_ appearance: TerminalAppearance, scale: Double) throws -> Image {
    try Task.checkCancellation()
    if surface?.scale != scale || surface?.matches(appearance) != true {
      surface = try TerminalSurface(
        scale: scale, transparentBackground: true, appearance: appearance)
    }
    let width = Int((Double(Self.width) * scale).rounded())
    let height = Int((Double(Self.height) * scale).rounded())
    guard let surface, let grid = surface.grid(width: width, height: height),
      let device = MTLCreateSystemDefaultDevice()
    else { throw TerminalSurface.SurfaceError.device }
    let descriptor = MTLTextureDescriptor.texture2DDescriptor(
      pixelFormat: .bgra8Unorm, width: width, height: height, mipmapped: false)
    descriptor.storageMode = .shared
    descriptor.usage = .renderTarget
    guard let target = device.makeTexture(descriptor: descriptor) else {
      throw TerminalSurface.SurfaceError.device
    }
    let terminal = try grid.newTerminal(appearance)
    let line = "~/src %  AaBb  0O  1lI  {[]}  =>  +- ".prefix(Int(grid.columns) - 1)
    terminal.write(Data("\u{1B}[\((grid.rows + 1) / 2);1H\(line)".utf8))
    try surface.draw(terminal, grid: grid, into: target)
    let text = try image(target)
    try Task.checkCancellation()
    let background = try pipeline ?? BackgroundPipeline(device: device)
    pipeline = background
    let style = appearance.controls.apply(
      to: appearance.backdrop, baseColor: appearance.backgroundColor)
    let command = try background.encode(into: target, at: 4, style: style.shaderStyle)
    command.commit()
    command.waitUntilCompleted()
    guard command.status == .completed else { throw TerminalSurface.SurfaceError.command }
    return try Image(text: text, backdrop: image(target))
  }

  private func image(_ texture: MTLTexture) throws -> CGImage {
    let stride = texture.width * 4
    var data = Data(count: stride * texture.height)
    data.withUnsafeMutableBytes { pixels in
      guard let base = pixels.baseAddress else { return }
      texture.getBytes(
        base, bytesPerRow: stride,
        from: MTLRegionMake2D(0, 0, texture.width, texture.height), mipmapLevel: 0)
    }
    let info = CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedFirst.rawValue)
      .union(.byteOrder32Little)
    guard let provider = CGDataProvider(data: data as CFData),
      let space = CGColorSpace(name: CGColorSpace.displayP3),
      let image = CGImage(
        width: texture.width, height: texture.height, bitsPerComponent: 8, bitsPerPixel: 32,
        bytesPerRow: stride, space: space, bitmapInfo: info, provider: provider,
        decode: nil, shouldInterpolate: false, intent: .defaultIntent)
    else { throw TerminalSurface.SurfaceError.device }
    return image
  }
}
