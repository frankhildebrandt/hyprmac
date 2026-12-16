import AppKit

/// One nonactivating surface per display. Only participating tiles have an opaque backing.
@MainActor
final class StreamPanel {
  private let window: NSPanel
  private let covers = CALayer()
  private let images = CALayer()
  let area: CGRect
  let fps: Int

  /// Keep an empty panel ready only on displays with an eligible window.
  static func prepare(for frames: [CGRect], reusing panels: [StreamPanel]) -> [StreamPanel] {
    let screens = NSScreen.screens
    guard let top = screens.first?.frame.maxY else { return [] }
    return screens.compactMap { screen in
      let area = screen.visibleFrame.topLeftCoordinates(top: top)
      guard frames.contains(where: area.intersects) else { return nil }
      return panels.first { $0.area == area && $0.fps == screen.maximumFramesPerSecond }
        ?? StreamPanel(screen: screen, area: area)
    }
  }

  private init?(screen: NSScreen, area: CGRect) {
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

  /// AppKit can still report an ordered, unobscured panel as occluded.
  func confirmedOnScreen() -> Bool {
    guard window.isVisible, let number = CGWindowID(exactly: window.windowNumber) else {
      return false
    }
    return StreamScene.read(excluding: nil).uncoveredFrame(number: number, pid: getpid()) == area
  }

  func show(image: CALayer, cover: CALayer) {
    covers.addSublayer(cover)
    images.addSublayer(image)
    if !window.isVisible { window.orderFrontRegardless() }
  }

  func hideIfEmpty() {
    if images.sublayers?.isEmpty != false { window.orderOut(nil) }
  }
}
