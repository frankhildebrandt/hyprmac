import CoreGraphics
import Testing

@testable import WindowAnimation

@Test func mapsGlobalTopLeftCoordinatesToLocalLayerCoordinates() {
  let layout = SnapshotLayout(region: CGRect(x: 3840, y: -498, width: 1440, height: 2530))
  let top = CGRect(x: 3856, y: -480, width: 1408, height: 810)
  #expect(layout.localFrame(top) == CGRect(x: 16, y: 1702, width: 1408, height: 810))
}

@Test func waitsForAllRealWindowsIncludingTheSlowest() {
  let a = CGRect(x: 100, y: 50, width: 400, height: 200)
  let b = CGRect(x: 100, y: 260, width: 400, height: 200)
  let targets = [a, b]
  #expect(!SnapshotLayout.canReveal(observed: [a], targets: targets))
  #expect(!SnapshotLayout.canReveal(observed: [a, b.insetBy(dx: 5, dy: 0)], targets: targets))
  #expect(SnapshotLayout.canReveal(observed: [a, b.offsetBy(dx: 0.5, dy: 0)], targets: targets))
}
