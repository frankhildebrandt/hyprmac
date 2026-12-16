import Testing

@testable import WindowAnimation

@Test func countsEachChangedPixelOnceAcrossRGBChannels() {
  let reference: [UInt8] = [255, 255, 255, 0, 60, 70, 80, 0, 90, 90, 90, 0]
  let sample: [UInt8] = [20, 20, 20, 0, 60, 70, 80, 1, 90, 90, 97, 0]
  let difference = PixelDifference(reference: reference, sample: sample)
  #expect(difference.changed == 2)
}

@Test func reportsTheLargestAbsoluteChannelDifferenceAcrossPixels() {
  let difference = PixelDifference(
    reference: [10, 52, 200, 0, 3, 5, 6, 0],
    sample: [10, 51, 2, 0, 3, 150, 6, 255])
  #expect(difference.peak == 198)
}
