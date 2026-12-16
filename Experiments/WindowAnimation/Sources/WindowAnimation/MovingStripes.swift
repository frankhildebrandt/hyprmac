import AppKit

/// One 32-point period fits exactly inside the exposed part of the parked window.
@MainActor
final class MovingStripes {
  static let period = 32
  static let pointsPerSecond = 60.0
  private let view: NSView

  init(in window: NSWindow) {
    guard let content = window.contentView else { fail("Background unavailable.") }
    view = NSView(frame: content.bounds)
    let root = CALayer()
    root.backgroundColor = NSColor.white.cgColor
    view.layer = root
    view.wantsLayer = true
    content.addSubview(view)
    let bands = CALayer()
    bands.frame = view.bounds
    root.addSublayer(bands)
    for y in stride(from: 0, through: Int(view.bounds.height), by: Self.period) {
      let stripe = CALayer()
      stripe.backgroundColor = NSColor.black.cgColor
      stripe.frame = CGRect(x: 0, y: CGFloat(y), width: view.bounds.width, height: 8)
      bands.addSublayer(stripe)
    }
    let animation = CABasicAnimation(keyPath: "transform.translation.y")
    animation.fromValue = 0
    animation.toValue = -Self.period
    animation.duration = Double(Self.period) / Self.pointsPerSecond
    animation.timingFunction = CAMediaTimingFunction(name: .linear)
    animation.repeatCount = .infinity
    bands.add(animation, forKey: "scroll")
  }

  func stop() {
    view.removeFromSuperview()
  }

  /// Read the outermost column and a reference eight points further inside the same image.
  static func lag(in image: CGImage, capture: CornerCapture, left: Bool) -> Int? {
    let scale = Int(capture.screen.backingScaleFactor)
    let pixels = capture.pixels(image)
    let height = period * scale
    guard image.height >= height, image.width > 8 * scale else { return nil }
    func column(_ distance: Int) -> [UInt8] {
      let x = left ? distance : image.width - 1 - distance
      return ((image.height - height)..<image.height).map { y in
        pixels[(y * image.width + x) * 4]
      }
    }
    return StripeLag.pixels(live: column(8 * scale), overlay: column(0))
  }
}
