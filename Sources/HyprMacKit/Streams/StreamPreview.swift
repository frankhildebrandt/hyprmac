import AppKit

@MainActor
final class StreamPreview {
  let number: CGWindowID
  let pid: pid_t
  let panel: StreamPanel
  let handoff: StreamHandoff
  var completed = false
  private let image = CALayer()
  private let cover = CAShapeLayer()
  private let motion: StreamMotion

  init(window: NativeWindow, panel: StreamPanel, motion: StreamMotion, target: CGRect) {
    number = window.number
    pid = window.pid
    self.panel = panel
    self.motion = motion
    handoff = StreamHandoff(end: motion.start + motion.duration, target: target)
  }

  func show(
    _ snapshot: CGImage, from: CGRect, covering actual: CGRect, curve: [Double],
    replacing previous: StreamPreview?
  ) {
    CATransaction.begin()
    CATransaction.setDisableActions(true)
    cover.frame = CGRect(origin: .zero, size: motion.area.size)
    cover.fillColor = NSColor.black.cgColor
    maskWindow(at: actual)
    image.contents = previous?.image.contents ?? snapshot
    image.frame = motion.local(from)
    let bounds = image.bounds
    let position = image.position
    image.frame = motion.local(handoff.target)
    for (key, value) in [
      ("bounds", NSValue(rect: bounds)), ("position", NSValue(point: position)),
    ] {
      let animation = CABasicAnimation(keyPath: key)
      animation.fromValue = value
      animation.beginTime = motion.start
      animation.duration = motion.duration
      animation.timingFunction = CAMediaTimingFunction(
        controlPoints: Float(curve[0]), Float(curve[1]), Float(curve[2]), Float(curve[3]))
      animation.fillMode = .backwards
      image.add(animation, forKey: key)
    }
    panel.show(image: image, cover: cover)
    previous?.hide()
    CATransaction.commit()
    CATransaction.flush()
  }

  /// Keep gaps and unrelated regions of the display transparent.
  func maskWindow(at frame: CGRect) {
    let path = CGMutablePath()
    path.addRect(motion.local(frame))
    path.addRect(motion.local(handoff.target))
    CATransaction.begin()
    CATransaction.setDisableActions(true)
    cover.path = path
    CATransaction.commit()
  }

  var presentationFrame: CGRect? { image.presentation().map { motion.global($0.frame) } }
  var visible: Bool { panel.visible && presentationFrame != nil }

  func hide() {
    image.removeFromSuperlayer()
    image.contents = nil
    cover.removeFromSuperlayer()
    panel.hideIfEmpty()
  }
}
