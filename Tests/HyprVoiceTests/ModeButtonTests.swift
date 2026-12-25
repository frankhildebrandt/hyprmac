import AppKit
import HyprConfig
import HyprVoice
import SwiftUI
import Testing

@MainActor private func render(_ mode: VoiceMode?) throws -> CGImage {
  let button = ModeButton(mode: mode, text: AppText(), next: {})
  let meter = RecordingMeter(
    time: "00:07", trace: VoiceTrace(), processing: false, opaque: true, mode: button)
  let renderer = ImageRenderer(content: meter.environment(\.colorScheme, .dark))
  renderer.scale = 2
  let image = try #require(renderer.cgImage)
  if let folder = ProcessInfo.processInfo.environment["MODE_IMAGES"] {
    let png = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])
    try png?.write(to: URL(filePath: folder).appending(path: "\(mode?.id ?? "off").png"))
  }
  return image
}

@Test @MainActor func theMeterGrowsForTheModeButtonAndFitsTheReservedPlace() throws {
  let plain = try render(nil)
  #expect(plain.width == Int(OverlayPlacement.meterWidth(modes: true)) * 2)
  #expect(plain.height == 108)
  let screen = CGRect(x: 0, y: 0, width: 1440, height: 900)
  let pair = OverlayPlacement.panels(for: nil, window: nil, available: screen, modes: true)
  #expect(pair.meter.width == OverlayPlacement.meterWidth(modes: true))
}

@Test @MainActor func everyModeLooksDifferentInTheMeter() throws {
  let modes = VoiceSettings().modes
  let images = try ([nil] + modes.map(Optional.some)).map { mode in
    try #require(render(mode).dataProvider?.data) as Data
  }
  #expect(Set(images).count == modes.count + 1)
}
