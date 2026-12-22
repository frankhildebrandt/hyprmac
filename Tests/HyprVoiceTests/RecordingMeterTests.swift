import AppKit
import HyprVoice
import SwiftUI
import Testing

@MainActor private func renderMeter(
  _ trace: VoiceTrace, processing: Bool, scheme: ColorScheme = .dark
) throws -> CGImage {
  let meter = RecordingMeter(time: "01:25", trace: trace, processing: processing, opaque: true)
  let renderer = ImageRenderer(content: meter.environment(\.colorScheme, scheme))
  renderer.scale = 2
  return try #require(renderer.cgImage)
}

@Test @MainActor func onlyTheListeningMeterRespondsToTheAudioTrace() throws {
  var loud = VoiceTrace()
  loud.record(1, at: 0)

  /// Allow a single rounding step per channel between independently rendered images.
  func changesImage(processing: Bool) throws -> Bool {
    let quietImage = try renderMeter(VoiceTrace(), processing: processing)
    let loudImage = try renderMeter(loud, processing: processing)
    let quietPixels = try #require(quietImage.dataProvider?.data) as Data
    let loudPixels = try #require(loudImage.dataProvider?.data) as Data
    try #require(quietPixels.count == loudPixels.count)
    return zip(quietPixels, loudPixels).contains { abs(Int($0) - Int($1)) > 1 }
  }

  #expect(try changesImage(processing: false))
  #expect(try !changesImage(processing: true))
}

@Test(arguments: [ColorScheme.light, .dark]) @MainActor
func theFirstProcessingFrameShowsThreeRoundDotsInPlaceOfTheWave(_ scheme: ColorScheme) throws {
  let image = try renderMeter(VoiceTrace(), processing: true, scheme: scheme)
  #expect(image.width == 528 && image.height == 108)
  let bitmap = NSBitmapImageRep(cgImage: image)

  func colored(_ x: Int, _ y: Int) -> Bool {
    let color = bitmap.colorAt(x: x, y: y)?.usingColorSpace(.deviceRGB)
    return (color?.saturationComponent ?? 0) > 0.08
  }

  let dots = (image.width / 3..<image.width).split { !colored($0, image.height / 2) }
  try #require(dots.count == 3)
  for dot in dots {
    let x = try #require(dot.first) + dot.count / 2
    let height = (0..<image.height).count { colored(x, $0) }
    #expect(abs(dot.count - height) <= 2)
  }
}

@MainActor private func dotOpacities(reduced: Bool) throws -> [CGFloat] {
  let renderer = ImageRenderer(content: ProcessingDots(reduced: reduced))
  renderer.scale = 2
  let bitmap = NSBitmapImageRep(cgImage: try #require(renderer.cgImage))
  let row = (0..<bitmap.pixelsWide).map {
    bitmap.colorAt(x: $0, y: bitmap.pixelsHigh / 2)?.alphaComponent ?? 0
  }
  return row.split(separator: 0).compactMap { $0.max() }
}

@Test @MainActor func processingHighlightsOneDotImmediately() throws {
  let dots = try dotOpacities(reduced: false)
  #expect(dots.count == 3)
  #expect(dots.count { $0 > 0.9 } == 1)
}

@Test @MainActor func reducedMotionKeepsAllThreeProcessingDotsLit() throws {
  #expect(try dotOpacities(reduced: true) == [1, 1, 1])
}
