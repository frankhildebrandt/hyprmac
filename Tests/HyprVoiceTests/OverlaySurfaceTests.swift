import AppKit
import HyprVoice
import SwiftUI
import Testing

@MainActor private func render(
  _ view: some View, scheme: ColorScheme
) throws -> NSBitmapImageRep {
  let image = ImageRenderer(content: view.environment(\.colorScheme, scheme))
  image.scale = 2
  return NSBitmapImageRep(cgImage: try #require(image.cgImage))
}

@Test @MainActor func theRecordingMeterIsTranslucentAndHonorsBothMacAppearances() throws {
  func meter(opaque: Bool = false) -> some View {
    RecordingMeter(time: "01:25", trace: VoiceTrace(), processing: false, opaque: opaque)
  }
  let light = try render(meter(), scheme: .light)
  let dark = try render(meter(), scheme: .dark)
  let solid = try render(meter(opaque: true), scheme: .dark)
  #expect(light.pixelsWide == 528)
  #expect(light.pixelsHigh == 108)
  func sample(_ image: NSBitmapImageRep) throws -> NSColor {
    try #require(image.colorAt(x: 192, y: 22)?.usingColorSpace(.deviceRGB))
  }
  let day = try sample(light)
  let night = try sample(dark)
  #expect(day.brightnessComponent > night.brightnessComponent + 0.4)
  #expect((0.2...0.8).contains(day.alphaComponent))
  #expect((0.2...0.8).contains(night.alphaComponent))
  #expect(try sample(solid).alphaComponent == 1)
  #expect(dark.colorAt(x: 0, y: 0)?.alphaComponent == 0)
}

@Test @MainActor func onlyTheUpperEdgeFadesWhenWordsRunOffTheTop() throws {
  let words = "Erste Zeile\nZweite Zeile\nAktuelle Wörter"
  func paper(_ words: String) throws -> NSBitmapImageRep {
    try render(TranscriptCard(words: words, width: 424, opaque: true), scheme: .dark)
  }
  let short = try paper("Nur eine Zeile")
  let lines = try paper(words)
  let overflow = try paper("Alte Zeile\n" + words)
  #expect(short.pixelsHigh == 108)
  #expect(lines.pixelsWide == 848)
  #expect(lines.pixelsHigh == 204)
  #expect(lines.pixelsHigh == overflow.pixelsHigh)
  func largestDifference(in range: Range<Int>) throws -> Int {
    let a = try #require(lines.bitmapData)
    let b = try #require(overflow.bitmapData)
    try #require(lines.bitsPerPixel == 32 && overflow.bitsPerPixel == 32)
    try #require(lines.pixelsWide == overflow.pixelsWide && lines.pixelsHigh >= range.upperBound)
    var maximum = 0
    for row in range {
      for x in 0..<(lines.pixelsWide * 4) {
        let left = a[row * lines.bytesPerRow + x]
        let right = b[row * overflow.bytesPerRow + x]
        maximum = max(maximum, abs(Int(left) - Int(right)))
      }
    }
    return maximum
  }
  let fade = try largestDifference(in: 6..<60)
  let rounding = try largestDifference(in: 106..<172)
  #expect(fade > 32)
  #expect(rounding <= 1)
}
