import Foundation
import Testing

@testable import HyprAvatarApp

/// The lower three resonances that make a vowel out of a buzzing voice, in hertz.
private struct Vowel: Sendable, CustomTestStringConvertible {
  let name: String
  let resonances: [Double]
  var testDescription: String { name }
}

/// A voice of 120 hertz at the rate of the reader. The resonances follow each other as in a throat.
private func sing(_ vowel: Vowel, seconds: Double, loudness: Double = 0.1) -> [Float] {
  let pitch = 120.0
  let tones = (1..<60).map { index in
    let frequency = pitch * Double(index)
    let gain = (vowel.resonances + [3500, 4500]).reduce(1 / Double(index)) { gain, resonance in
      let ratio = frequency / resonance
      return gain / hypot(1 - ratio * ratio, ratio * 90 / resonance)
    }
    return (frequency: frequency, gain: gain)
  }
  let power = sqrt(tones.reduce(0) { $0 + $1.gain * $1.gain } / 2)
  return samples(seconds) { time in
    tones.reduce(0) { $0 + $1.gain * sin(2 * .pi * $1.frequency * time) } * loudness / power
  }
}

private func samples(_ seconds: Double, _ value: (Double) -> Double) -> [Float] {
  (0..<Int(seconds * Double(LipReader.rate))).map {
    Float(value(Double($0) / Double(LipReader.rate)))
  }
}

private func noise(_ seconds: Double, loudness: Double) -> [Float] {
  var random = SystemRandomNumberGenerator()
  return samples(seconds) { _ in Double.random(in: -loudness...loudness, using: &random) }
}

private let ah = Vowel(name: "aa", resonances: [750, 1250, 2600])

private func total(_ visemes: [String: Double]?) -> Double { visemes?.values.reduce(0, +) ?? 0 }

@Test(arguments: [
  ah, Vowel(name: "E", resonances: [420, 2200, 2800]),
  Vowel(name: "I", resonances: [250, 2300, 3000]), Vowel(name: "O", resonances: [450, 780, 2600]),
  Vowel(name: "U", resonances: [270, 700, 2500]),
])
private func aSungVowelGetsItsOwnShape(_ vowel: Vowel) {
  var reader = LipReader()
  _ = reader.read(noise(0.5, loudness: 0.001))
  let visemes = reader.read(sing(vowel, seconds: 0.4)) ?? [:]
  #expect(visemes.max { $0.value < $1.value }?.key == vowel.name, "\(visemes)")
  #expect(total(visemes) > 0.8 && total(visemes) <= 1.0001)
}

@Test func aHissHardlyOpensTheMouth() {
  var reader = LipReader()
  _ = reader.read(noise(0.5, loudness: 0.001))
  /// The difference of neighbouring samples leaves the high tones of a noise.
  let hiss = noise(0.4, loudness: 0.2)
  let high = zip(hiss.dropFirst(), hiss).map { $0 - $1 }
  let sharp = zip(high.dropFirst(), high).map { $0 - $1 }
  let visemes = reader.read(sharp) ?? [:]
  #expect(visemes.max { $0.value < $1.value }?.key == "SS", "\(visemes)")
}

@Test(arguments: [0, 0.0005, 0.02])
func aQuietRoomAndASteadyFanKeepTheMouthClosed(_ loudness: Double) {
  var reader = LipReader()
  for _ in 0..<40 {
    let visemes = reader.read(noise(0.1, loudness: loudness))
    #expect(visemes == [:])
  }
}

@Test func aQuietVoiceOpensTheMouthAsFarAsALoudOne() {
  for loudness in [0.01, 0.3] {
    var reader = LipReader()
    _ = reader.read(noise(0.5, loudness: 0.0005))
    let visemes = reader.read(sing(ah, seconds: 0.3, loudness: loudness))
    #expect(total(visemes) > 0.8)
  }
}

@Test func theMouthClosesInAPauseAndOpensAgain() {
  var reader = LipReader()
  _ = reader.read(noise(0.5, loudness: 0.001))
  for _ in 0..<3 {
    let spoken = reader.read(sing(ah, seconds: 0.3))
    let pause = reader.read(noise(0.2, loudness: 0.001))
    #expect(total(spoken) > 0.8 && pause == [:])
  }
}

@Test func smallPortionsOfSoundAddUpToOneWindow() {
  var reader = LipReader()
  let voice = sing(ah, seconds: 0.1)
  let first = reader.read(voice.prefix(170))
  #expect(first == nil)
  let answers = stride(from: 170, to: voice.count - 170, by: 170).map {
    reader.read(voice[$0..<$0 + 170])
  }
  #expect(answers.contains { $0 != nil } && answers.contains { $0 == nil })
}
