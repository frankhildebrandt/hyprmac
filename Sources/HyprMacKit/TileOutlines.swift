import AppKit

/// One transparent, click-through surface per affected monitor. It never contains window images.
@MainActor final class TileOutlines {
  private var surfaces: [Surface] = []
  var visibleCount: Int { surfaces.count { $0.window.isVisible } }

  func show(_ preview: DragProjection?, grabbed: String) {
    guard let preview, let top = NSScreen.screens.first?.frame.maxY else { return hide() }
    var active: [Surface] = []
    for screen in NSScreen.screens {
      let area = screen.visibleFrame.topLeftCoordinates(top: top)
      let changes = preview.changes.filter {
        area.intersects($0.value) && $0.value.width > 4 && $0.value.height > 4
      }
      guard !changes.isEmpty else { continue }
      let surface = surfaces.first { $0.area == area } ?? Surface(screen: screen, area: area)
      surface.render(changes, grabbed: grabbed)
      active.append(surface)
    }
    for old in surfaces where !active.contains(where: { $0 === old }) { old.window.orderOut(nil) }
    surfaces = active
  }

  func hide() {
    for surface in surfaces { surface.window.orderOut(nil) }
    surfaces.removeAll()
  }
}

@MainActor private final class Surface {
  let area: CGRect
  let window: NSPanel
  private let root = CALayer()
  private var tiles: [String: CALayer] = [:]

  init(screen: NSScreen, area: CGRect) {
    self.area = area
    window = NSPanel(overlaying: screen, level: .floating)
    window.contentView?.layer = root
    window.contentView?.wantsLayer = true
  }

  func render(_ frames: [String: CGRect], grabbed: String) {
    CATransaction.begin()
    CATransaction.setDisableActions(true)
    for id in tiles.keys where frames[id] == nil {
      tiles.removeValue(forKey: id)?.removeFromSuperlayer()
    }
    for (id, rect) in frames {
      let layer = tiles[id] ?? CALayer()
      if layer.superlayer == nil {
        root.addSublayer(layer)
        tiles[id] = layer
      }
      let target = id == grabbed
      let color = target ? NSColor.controlAccentColor : NSColor.white
      let local = CGRect(
        x: rect.minX - area.minX, y: area.maxY - rect.maxY, width: rect.width, height: rect.height)
      layer.frame = local.insetBy(dx: 2, dy: 2)
      layer.cornerRadius = 12
      layer.borderWidth = target ? 4 : 2
      layer.borderColor = color.withAlphaComponent(target ? 1 : 0.8).cgColor
      layer.backgroundColor = color.withAlphaComponent(target ? 0.24 : 0.075).cgColor
      layer.shadowColor = NSColor.black.cgColor
      layer.shadowOpacity = 0.35
      layer.shadowRadius = 4
      layer.shadowOffset = .zero
      layer.shadowPath = CGPath(
        roundedRect: layer.bounds, cornerWidth: 12, cornerHeight: 12, transform: nil)
    }
    CATransaction.commit()
    if !window.isVisible { window.orderFrontRegardless() }
  }
}

extension NSPanel {
  /// A transparent surface over the usable area of a screen that never takes clicks or focus.
  convenience init(overlaying screen: NSScreen, level: NSWindow.Level) {
    let frame = screen.visibleFrame
    self.init(
      contentRect: frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered,
      defer: false)
    self.level = level
    hidesOnDeactivate = false
    hasShadow = false
    isOpaque = false
    ignoresMouseEvents = true
    backgroundColor = .clear
    collectionBehavior = [.transient, .ignoresCycle]
    setFrame(frame, display: false)
  }
}
