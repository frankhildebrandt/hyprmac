import Accelerate

/// Finds the shape of the mouth in the sound of a voice. It looks only at how loud the sound is and
/// how its energy is spread, so it follows every language and knows no words.
struct LipReader {
  static let rate = 16_000
  private static let (window, step) = (512, 256)
  private static let envelope = vDSP.window(
    ofType: Float.self, usingSequence: .hanningDenormalized, count: window, isHalfWindow: false)

  private let transform = try? vDSP.DiscreteFourierTransform(
    count: window, direction: .forward, transformType: .complexComplex, ofType: Float.self)
  private var samples: [Float] = []
  private var hall = Hall()

  /// The weights of the mouth shapes, which are empty in silence. Nothing if more samples are needed first.
  mutating func read(_ sound: some Sequence<Float>) -> [String: Double]? {
    samples += sound
    var visemes: [String: Double]?
    var start = 0
    while samples.count - start >= Self.window {
      visemes = shape(of: samples[start..<start + Self.window])
      start += Self.step
    }
    samples.removeFirst(start)
    return visemes
  }

  private mutating func shape(of sound: ArraySlice<Float>) -> [String: Double] {
    let bands = bands(of: Array(sound))
    let opening = hall.opening(at: decibels(bands.reduce(0, +)))
    return opening > 0 ? MouthShape.weights(bands.map(decibels)).mapValues { $0 * opening } : [:]
  }

  /// The energy in each band of the mouth shapes.
  private func bands(of sound: [Float]) -> [Float] {
    guard let transform else { return MouthShape.bands.map { _ in 0 } }
    let (real, imaginary) = transform.transform(
      real: vDSP.multiply(sound, Self.envelope),
      imaginary: [Float](repeating: 0, count: Self.window))
    let energy = vDSP.add(vDSP.square(real), vDSP.square(imaginary))
    return MouthShape.bands.map { band in
      vDSP.sum(
        energy[
          band.lowerBound * Self.window / Self.rate..<band.upperBound * Self.window / Self.rate])
    }
  }

  private func decibels(_ energy: Float) -> Double { 10 * log10(Double(max(energy, 1e-12))) }
}

/// How loud the room and the voice in it are. Both change slowly, so a quiet voice moves the lips as
/// much as a loud one and a fan does not move them at all. All values are in decibels.
private struct Hall {
  /// Nothing but the zeros of a microphone that is still starting is quieter than this.
  private static let nothing = -60.0
  /// The voice is at least this much louder than the room.
  private static let distance = 28.0
  private static let quietestVoice = 0.0
  /// The lips begin to open this far below the loudest sounds of the voice, and are open near them.
  private static let (closed, open) = (20.0, 5.0)
  /// By how much the room seems louder and the voice quieter after each step.
  private static let drift = 0.03

  private var room: Double?
  private var voice = quietestVoice

  /// From 0 for the noise of the room to 1 for a loud vowel.
  mutating func opening(at level: Double) -> Double {
    guard level > Self.nothing else { return 0 }
    let room = min(level, (room ?? level) + Self.drift)
    self.room = room
    voice = max(level, voice - Self.drift, room + Self.distance, Self.quietestVoice)
    let share = (level - voice + Self.closed) / (Self.closed - Self.open)
    return min(max(share, 0), 1)
  }
}
