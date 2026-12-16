import CoreGraphics
import Testing

@testable import WindowAnimation

@Test func tilesThreeWindowsOnAnOffsetPortraitDisplay() {
  let layout = LiveLayout(area: CGRect(x: 3840, y: -528, width: 1440, height: 2560))
  #expect(
    layout.rows == [
      CGRect(x: 3856, y: -512, width: 1408, height: 832),
      CGRect(x: 3856, y: 336, width: 1408, height: 832),
      CGRect(x: 3856, y: 1184, width: 1408, height: 832),
    ])
}
