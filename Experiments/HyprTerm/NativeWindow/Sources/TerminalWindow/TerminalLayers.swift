import Metal
import QuartzCore

@MainActor public final class TerminalLayers {
  public let root: CALayer
  public let text = CAMetalLayer()
  private let background: CALayer?
  public var clouds: CAMetalLayer? { background as? CAMetalLayer }

  public init(settings: WindowSettings? = nil) {
    text.pixelFormat = .bgra8Unorm
    text.device = MTLCreateSystemDefaultDevice()
    text.framebufferOnly = false
    let space = CGColorSpace(name: CGColorSpace.displayP3) ?? CGColorSpaceCreateDeviceRGB()
    text.colorspace = space
    text.contentsGravity = .topLeft
    text.allowsNextDrawableTimeout = true
    guard let settings, settings.needsBackgroundLayer else {
      text.isOpaque = true
      root = text
      background = nil
      return
    }

    text.isOpaque = false
    root = CALayer()
    let background: CALayer
    if settings.backgroundShader == .hotPinkClouds, settings.backgroundOpacity > 0 {
      let metal = CAMetalLayer()
      metal.device = text.device
      metal.colorspace = text.colorspace
      metal.pixelFormat = .bgra8Unorm
      background = metal
    } else {
      background = CALayer()
    }
    self.background = background
    background.backgroundColor = CGColor(
      colorSpace: space, components: [22 / 255, 24 / 255, 29 / 255, 1])
    background.opacity = Float(settings.backgroundOpacity)
    root.addSublayer(background)
    root.addSublayer(text)
  }

  /// Always present the terminal at native resolution. Bound only the moving backdrop.
  public func resize(in bounds: CGRect, pixels: CGSize, scale: CGFloat) {
    CATransaction.begin()
    CATransaction.setDisableActions(true)
    defer { CATransaction.commit() }
    if let background {
      background.frame = bounds
      text.frame = bounds
    }
    text.contentsScale = scale
    text.drawableSize = pixels
    if let clouds {
      let factor = min(1, 1280 / max(bounds.width, bounds.height))
      clouds.drawableSize = CGSize(
        width: max(1, (bounds.width * factor).rounded()),
        height: max(1, (bounds.height * factor).rounded()))
    }
  }
}
