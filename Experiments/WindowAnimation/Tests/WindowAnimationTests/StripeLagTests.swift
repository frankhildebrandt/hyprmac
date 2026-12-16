import Testing

@testable import WindowAnimation

@Test func measuresTheTrailingStripeInPixels() {
  let live: [UInt8] = [255, 255, 255, 0, 0, 255, 255, 255]
  let overlay: [UInt8] = [255, 0, 0, 255, 255, 255, 255, 255]
  #expect(StripeLag.pixels(live: live, overlay: overlay) == 2)
}

@Test func rejectsAnAmbiguousOverlayInsteadOfReportingZeroLag() {
  let live: [UInt8] = [255, 0, 0, 255, 255, 255, 255, 255]
  let overlay: [UInt8] = [255, 0, 255, 255, 255, 0, 255, 255]
  #expect(StripeLag.pixels(live: live, overlay: overlay) == nil)
}

@Test func followsTheStripeAcrossTheBottomOfTheSample() {
  let live: [UInt8] = [255, 0, 0, 255, 255, 255, 255, 255]
  let overlay: [UInt8] = [0, 255, 255, 255, 255, 255, 255, 0]
  #expect(StripeLag.pixels(live: live, overlay: overlay) == 2)
}
