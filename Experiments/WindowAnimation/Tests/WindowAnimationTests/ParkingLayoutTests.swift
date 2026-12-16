import CoreGraphics
import Testing

@testable import WindowAnimation

private let display = CGRect(x: -1200, y: -300, width: 1200, height: 900)
private let size = CGSize(width: 400, height: 250)

@Test func leavesOnePointAtEachLowerCornerOfAnOffsetDisplay() {
  let layout = ParkingLayout(displays: [display])
  #expect(
    layout.targets(for: size, on: 0) == [
      CGRect(x: -1599, y: -549, width: 400, height: 250),
      CGRect(x: -1, y: -549, width: 400, height: 250),
    ])
}

@Test func aSharedEdgeHasNoVisibleArea() {
  let layout = ParkingLayout(displays: [display])
  let parked = CGRect(x: 0, y: -518, width: 400, height: 250)
  #expect(layout.overlaps(of: parked) == [.zero])
}

@Test func reportsOverlapOnEveryDisplayAfterMacOSAdjustsThePosition() {
  let left = CGRect(x: -2300, y: -300, width: 1100, height: 900)
  let right = CGRect(x: 0, y: -300, width: 1100, height: 900)
  let layout = ParkingLayout(displays: [left, display, right])
  let parked = CGRect(x: -40, y: -451, width: 400, height: 250)
  #expect(
    layout.overlaps(of: parked) == [
      .zero, CGSize(width: 40, height: 99), CGSize(width: 360, height: 99),
    ])
}

@Test func canProbeZeroOverlapEvenWhenDisplaysShareAnEdge() {
  let below = CGRect(x: -1200, y: -1200, width: 1200, height: 900)
  let layout = ParkingLayout(displays: [display, below])
  #expect(
    layout.targets(for: size, on: 0, inset: 0) == [
      CGRect(x: -1600, y: -550, width: 400, height: 250),
      CGRect(x: 0, y: -550, width: 400, height: 250),
    ])
}

@Test func skipsTheCornerThatWouldExposeTheWindowOnANeighbor() {
  let neighbor = CGRect(x: 0, y: -400, width: 1400, height: 1100)
  let layout = ParkingLayout(displays: [neighbor, display])
  #expect(
    layout.targets(for: size, on: 1) == [
      CGRect(x: -1599, y: -549, width: 400, height: 250)
    ])
}
