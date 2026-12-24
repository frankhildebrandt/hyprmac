import Foundation
import HyprVoice
import Testing

@Test func waveformFollowsAudioButReducedMotionStopsTravelAndTheEndsStayQuiet() {
  func bars(_ level: Double, _ time: Double, _ reduced: Bool = false) -> [Double] {
    Waveform.bars(level: level, time: time, reduceMotion: reduced)
  }
  let quiet = bars(0, 0)
  let loud = bars(0.9, 0)
  #expect(loud.count > 30)
  #expect(loud != bars(0.9, 0.3))
  #expect(bars(0.9, 0, true) == bars(0.9, 0.3, true))
  #expect(loud.allSatisfy { $0 > 0 && $0 <= 1 })
  #expect((quiet.max() ?? 1) < 0.3)
  #expect((loud.max() ?? 0) > 0.6)
  #expect((loud.first ?? 1) < 0.25 && (loud.last ?? 1) < 0.25)
}

@Test func accessibilityCoordinatesAreConvertedRelativeToThePrimaryDisplay() {
  let top = CGRect(x: 125, y: 120, width: 0, height: 23)
  let above = CGRect(x: -600, y: -440, width: 150, height: 36)
  #expect(OverlayPlacement.appKitRect(top, primaryHeight: 900).minY == 757)
  let converted = OverlayPlacement.appKitRect(above, primaryHeight: 900)
  #expect(converted == CGRect(x: -600, y: 1304, width: 150, height: 36))
}
