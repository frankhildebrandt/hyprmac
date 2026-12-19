import Metal
import QuartzCore

@MainActor public final class TerminalLayers {
  public let root: CALayer
  public let text = CAMetalLayer()
  private var background: CALayer?
  public var shaderLayer: CAMetalLayer? { background as? CAMetalLayer }

  public init(settings: WindowSettings? = nil) {
    text.pixelFormat = .bgra8Unorm
    text.device = MTLCreateSystemDefaultDevice()
    text.framebufferOnly = false
    text.colorspace = CGColorSpace(name: CGColorSpace.displayP3) ?? CGColorSpaceCreateDeviceRGB()
    text.contentsGravity = .topLeft
    text.allowsNextDrawableTimeout = true
    guard let settings else {
      text.isOpaque = true
      root = text
      return
    }

    text.isOpaque = false
    root = CALayer()
    root.addSublayer(text)
    apply(settings.background(in: nil))
  }

  /// Keep the terminal drawable alive when a directory changes the backdrop.
  public func apply(_ style: BackgroundStyle) {
    guard root !== text else { return }
    CATransaction.begin()
    CATransaction.setDisableActions(true)
    defer { CATransaction.commit() }
    if background == nil || style.drawsShader != (shaderLayer != nil) {
      let layer = style.drawsShader ? makeSurface() : CALayer()
      background?.removeFromSuperlayer()
      root.insertSublayer(layer, below: text)
      background = layer
      fitBackground(to: text.frame)
    }
    let color = style.shaderStyle.base
    background?.backgroundColor = CGColor(
      colorSpace: text.colorspace ?? CGColorSpaceCreateDeviceRGB(),
      components: [CGFloat(color.x), CGFloat(color.y), CGFloat(color.z), 1])
    background?.opacity = Float(style.opacity)
  }

  private func makeSurface() -> CAMetalLayer {
    let metal = CAMetalLayer()
    metal.device = text.device
    metal.colorspace = text.colorspace
    metal.pixelFormat = .bgra8Unorm
    return metal
  }

  /// Always present the terminal at native resolution. Bound only the moving backdrop.
  public func resize(in bounds: CGRect, pixels: CGSize, scale: CGFloat) {
    CATransaction.begin()
    CATransaction.setDisableActions(true)
    defer { CATransaction.commit() }
    if background != nil {
      text.frame = bounds
      fitBackground(to: bounds)
    }
    text.contentsScale = scale
    text.drawableSize = pixels
  }

  private func fitBackground(to bounds: CGRect) {
    background?.frame = bounds
    guard let clouds = shaderLayer, !bounds.isEmpty else { return }
    let factor = min(1, 1280 / max(bounds.width, bounds.height))
    clouds.drawableSize = CGSize(
      width: max(1, (bounds.width * factor).rounded()),
      height: max(1, (bounds.height * factor).rounded()))
  }
}
