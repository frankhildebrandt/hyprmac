import AppKit

/// One nonactivating surface per display. Only participating tiles have an opaque backing.
@MainActor
final class StreamPanel {
  private let window: NSPanel
  private let covers = CALayer()
  private let images = CALayer()
  let area: CGRect
  let fps: Int

  init?(screen: NSScreen, area: CGRect) {
    self.area = area
    fps = screen.maximumFramesPerSecond
    let frame = screen.visibleFrame
    window = NSPanel(
      contentRect: frame, styleMask: [.borderless, .nonactivatingPanel],
      backing: .buffered, defer: false)
    window.level = .normal
    window.hidesOnDeactivate = false
    window.hasShadow = false
    window.isOpaque = false
    window.ignoresMouseEvents = true
    window.backgroundColor = .clear
    window.collectionBehavior = [.transient, .ignoresCycle]
    window.setFrame(frame, display: false)
    guard window.frame == frame, let view = window.contentView else { return nil }
    let root = CALayer()
    view.layer = root
    view.wantsLayer = true
    covers.frame = view.bounds
    images.frame = view.bounds
    root.addSublayer(covers)
    root.addSublayer(images)
  }

  var visible: Bool { window.occlusionState.contains(.visible) }

  func show(image: CALayer, cover: CALayer) {
    covers.addSublayer(cover)
    images.addSublayer(image)
    if !window.isVisible { window.orderFrontRegardless() }
  }

  func hideIfEmpty() {
    if images.sublayers?.isEmpty != false { window.orderOut(nil) }
  }
}
