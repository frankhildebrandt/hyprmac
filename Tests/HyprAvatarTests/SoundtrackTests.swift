import Foundation
import Testing

@testable import HyprAvatarApp

/// Every sample has the same value.
private func tone(_ value: UInt8, _ seconds: Double) -> Recording {
  Recording(samples: Data(repeating: value, count: 2 * Int(seconds * 10)), rate: 10)
}

private func levels(_ sound: Soundtrack, _ range: Range<Int>) -> [UInt8] {
  let data = sound.samples(range)
  return stride(from: 0, to: data.count, by: 2).map { data[$0] }
}

@Test func recordingsStandInTheSilenceAtTheirTimes() {
  var sound = Soundtrack()
  sound.play(tone(1, 0.3), at: 0.2)
  sound.play(tone(2, 0.2), at: 1)
  #expect(levels(sound, 0..<12) == [0, 0, 1, 1, 1, 0, 0, 0, 0, 0, 2, 2])
  #expect(levels(sound, 3..<6) == [1, 1, 0])
  #expect(levels(sound, 40..<42) == [0, 0])
}

@Test func anotherSoundOrSilenceEndsTheLastOne() {
  var sound = Soundtrack()
  sound.play(tone(1, 1), at: 0)
  sound.play(tone(2, 1), at: 0.3)
  sound.play(nil, at: 0.5)
  #expect(levels(sound, 0..<7) == [1, 1, 1, 2, 2, 0, 0])
}

@Test func aSilentFilmHasSamplesToo() {
  let sound = Soundtrack()
  #expect(sound.rate == 24000 && sound.samples(0..<5) == Data(count: 10))
}
