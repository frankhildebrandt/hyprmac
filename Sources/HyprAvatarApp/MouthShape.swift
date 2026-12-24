import Foundation

/// Mouth shapes that can be told apart by their sound. The stage knows how each one looks by its name.
enum MouthShape: String, CaseIterable {
  case a = "aa"
  case e = "E"
  case i = "I"
  case o = "O"
  case u = "U"
  case s = "SS"

  /// In hertz: the ground of the voice, two for the opening of the mouth, one for the tongue and the hiss.
  static let bands = [150..<500, 500..<800, 800..<1500, 1500..<3500, 3500..<8000]

  /// The usual energy of each band in decibels, compared with the whole sound. Measured with spoken vowels.
  private var sound: [Double] {
    switch self {
    case .a: [-6, -8, -3, -17, -28]
    case .e: [0, -15, -25, -13, -20]
    case .i: [0, -22, -32, -16, -22]
    case .o: [-1, -9, -16, -35, -35]
    case .u: [0, -16, -20, -35, -35]
    case .s: [-25, -28, -24, -8, -1]
    }
  }

  /// Quieter parts of a sound disappear in the noise of a room.
  private static let quietest = -35.0
  /// How far a sound may be from a shape and still resemble it.
  private static let tolerance = 7.0

  /// How much the sound resembles each shape. All weights together are 1.
  static func weights(_ levels: [Double]) -> [String: Double] {
    let whole = 10 * log10(levels.reduce(0) { $0 + pow(10, $1 / 10) })
    let sound = levels.map { max($0 - whole, quietest) }
    let distances = allCases.map { shape in
      zip(shape.sound, sound).reduce(0) { $0 + pow($1.0 - $1.1, 2) }
    }
    let nearest = distances.min() ?? 0
    let likeness = distances.map { exp((nearest - $0) / (2 * tolerance * tolerance)) }
    let sum = likeness.reduce(0, +)
    let pairs = zip(allCases, likeness).map { ($0.rawValue, $1 / sum) }
    return Dictionary(uniqueKeysWithValues: pairs.filter { $0.1 > 0.02 })
  }
}
