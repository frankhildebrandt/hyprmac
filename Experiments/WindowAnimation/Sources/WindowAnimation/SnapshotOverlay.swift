import AppKit

/// Cover only the transition region. Keep actual windows in their original stacking order.
@MainActor
final class SnapshotOverlay {
  enum Failure: Error {
    case windowsChanged, invalidPanel
  }

  private let panel: NSPanel
  private let layout: SnapshotLayout
  private let layers: [CALayer]
  private let root = CALayer()
  private var exposed: Set<Int> = []
  private var deferredTicks = 0

  init(windows: [LiveWindow], frames: [CGRect], targets: [CGRect], images: [CGImage]) throws {
    let ids = windows.map(\.id)
    let order = Self.backToFront(ids)
    guard images.count == ids.count, order.count == ids.count,
      windows.compactMap(\.observed) == frames,
      let main = NSScreen.screens.first
    else { throw Failure.windowsChanged }

    let region = (frames + targets).reduce(CGRect.null) { $0.union($1) }
    layout = SnapshotLayout(region: region)
    let frame = CGRect(
      x: region.minX, y: main.frame.maxY - region.maxY,
      width: region.width, height: region.height)
    panel = NSPanel(
      contentRect: frame, styleMask: [.borderless, .nonactivatingPanel],
      backing: .buffered, defer: false)
    panel.level = .floating
    panel.hidesOnDeactivate = false
    panel.hasShadow = false
    panel.isOpaque = false
    panel.backgroundColor = .clear
    panel.setFrame(frame, display: false)
    guard panel.frame == frame, let view = panel.contentView else { throw Failure.invalidPanel }
    root.backgroundColor = NSColor.black.cgColor
    view.layer = root
    view.wantsLayer = true
    layers = images.map { image in
      let layer = CALayer()
      layer.contents = image
      return layer
    }
    for i in order {
      layers[i].frame = layout.localFrame(frames[i])
      root.addSublayer(layers[i])
    }
  }

  private static func backToFront(_ ids: [CGWindowID]) -> [Int] {
    let info = CGWindowListCopyWindowInfo(.optionOnScreenOnly, kCGNullWindowID) as? [[String: Any]]
    return (info ?? []).reversed().compactMap { item in
      guard let id = item[kCGWindowNumber as String] as? CGWindowID else { return nil }
      return ids.firstIndex(of: id)
    }
  }

  func show(motions: [Motion]) {
    CATransaction.begin()
    CATransaction.setDisableActions(true)
    for (layer, motion) in zip(layers, motions) {
      let bounds = layer.bounds
      let position = layer.position
      layer.frame = layout.localFrame(motion.to)
      for (key, value) in [
        ("bounds", NSValue(rect: bounds)), ("position", NSValue(point: position)),
      ] {
        let animation = CABasicAnimation(keyPath: key)
        animation.fromValue = value
        animation.beginTime = motion.start
        animation.duration = motion.duration
        animation.timingFunction = CAMediaTimingFunction(controlPoints: 0.25, 0.1, 0.25, 1)
        animation.fillMode = .backwards
        layer.add(animation, forKey: key)
      }
    }
    panel.orderFrontRegardless()
    CATransaction.commit()
    CATransaction.flush()
  }

  var presentationFrames: [CGRect] {
    layers.compactMap { $0.presentation()?.frame }
  }

  /// AppKit visibility and presentation layers are proxies for readiness, not proof of scanout.
  func readyForWindowChanges(since start: CFTimeInterval) -> Bool {
    guard panel.occlusionState.contains(.visible), presentationFrames.count == layers.count else {
      deferredTicks += 1
      return false
    }
    print(
      String(
        format: "ready_offset_ms=%.2f deferred_ticks=%d",
        (CACurrentMediaTime() - start) * 1000, deferredTicks))
    return true
  }

  /// Cut holes only after motion stops. The matte keeps unfinished windows covered.
  func expose(_ ready: Set<Int>, handoff: SnapshotHandoff) {
    guard ready != exposed else { return }
    let path = CGMutablePath()
    path.addRect(root.bounds)
    for i in ready { path.addRect(layout.localFrame(handoff.targets[i])) }
    let mask = CAShapeLayer()
    mask.frame = root.bounds
    mask.path = path
    mask.fillRule = .evenOdd
    CATransaction.begin()
    CATransaction.setDisableActions(true)
    root.mask = ready.isEmpty ? nil : mask
    CATransaction.commit()
    CATransaction.flush()
    exposed = ready
    print(
      "exposed_indices=\(ready.sorted())",
      String(format: "partial_late_ms=%.2f", (CACurrentMediaTime() - handoff.end) * 1000))
  }

  func hide() {
    panel.orderOut(nil)
  }
}
