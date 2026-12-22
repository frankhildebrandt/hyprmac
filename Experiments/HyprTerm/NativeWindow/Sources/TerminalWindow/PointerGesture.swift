import AppKit
import VTSession

struct PointerGesture: Sendable {
  let action: Terminal.SelectionEvent
  let button: Terminal.MouseButton
  let point: CGPoint
  let modifiers: NSEvent.ModifierFlags
}

/// Keep each press, drag and release with its original recipient, even if Shift changes.
struct PointerRouting {
  enum Target { case selection, program }
  private var active: [Terminal.MouseButton: Target] = [:]

  mutating func target(for gesture: PointerGesture, in grid: Grid, view: Terminal) throws -> Target?
  {
    let button = gesture.button
    switch gesture.action {
    case .press:
      active[button] = nil
      if try !gesture.modifiers.contains(.shift) && view.mouseTracking && view.followsOutput {
        guard grid.containsCell(x: gesture.point.x, y: gesture.point.y) else { return nil }
        active[button] = .program
      } else if button == .left {
        active[button] = .selection
      }
      return active[button]
    case .drag: return active[button]
    case .release: return active.removeValue(forKey: button)
    }
  }
}
