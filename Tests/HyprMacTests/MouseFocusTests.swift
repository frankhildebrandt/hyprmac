import CoreGraphics
import Testing

@testable import HyprMacKit

@Test func mouseFocusUsesTheActualPointerTargetBehindAnUnmanagedOverlay() {
  let managed = ["45-1-172", "12-2-812"]
  let id = MouseFocus.target(in: managed, front: 920, hitTest: { 812 })
  #expect(id == "12-2-812")
}

@Test func mouseFocusKeepsTheFrontmostManagedWindowWithoutWaitingForAX() {
  let managed = ["45-1-172", "12-2-812"]
  let id = MouseFocus.target(in: managed, front: 172, hitTest: { nil })
  #expect(id == "45-1-172")
}
