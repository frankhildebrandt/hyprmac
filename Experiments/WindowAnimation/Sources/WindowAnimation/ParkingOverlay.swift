import AppKit

@MainActor
final class ParkingOverlay {
  let background: NSPanel
  let cover: NSPanel
  private let layer = CALayer()
  private let mask = CALayer()

  init(region: CGRect) {
    background = Self.panel(region)
    background.backgroundColor = .white
    let stripe = NSView(frame: CGRect(x: 0, y: 12, width: region.width, height: 7))
    stripe.wantsLayer = true
    stripe.layer?.backgroundColor = NSColor.orange.cgColor
    background.contentView?.addSubview(stripe)
    background.orderFrontRegardless()

    cover = Self.panel(region)
    cover.level = .floating
    cover.backgroundColor = .clear
    cover.isOpaque = false
    mask.backgroundColor = NSColor.black.cgColor
    layer.mask = mask
    cover.contentView?.layer = layer
    cover.contentView?.wantsLayer = true
  }

  private static func panel(_ region: CGRect) -> NSPanel {
    let panel = NSPanel(
      contentRect: region, styleMask: [.borderless, .nonactivatingPanel],
      backing: .buffered, defer: false)
    panel.ignoresMouseEvents = true
    panel.hidesOnDeactivate = false
    panel.hasShadow = false
    panel.animationBehavior = .none
    panel.setFrame(region, display: false)
    guard panel.frame == region else { fail("Test panel was repositioned.") }
    return panel
  }

  func show(_ image: CGImage, over rect: CGRect) {
    CATransaction.begin()
    CATransaction.setDisableActions(true)
    layer.contents = image
    mask.frame = rect.offsetBy(dx: -cover.frame.minX, dy: -cover.frame.minY)
    CATransaction.commit()
    if !cover.isVisible { cover.orderFrontRegardless() }
  }

  func hide() {
    cover.orderOut(nil)
    background.orderOut(nil)
  }
}
