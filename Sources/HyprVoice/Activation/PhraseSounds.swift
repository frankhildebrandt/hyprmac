import Foundation

/// The keyword model only knows English sounds. These are the ones it reports for German speech.
enum PhraseSounds {
  private static let limit = 128

  /// "$" marks the end of a word, where some letters sound different.
  private static let table: [String: [String]] = [
    "hey$": ["HH AY1", "HH EY1"], "sch": ["SH"], "tsch": ["CH"], "ch": ["HH", "K", "SH"],
    "ck": ["K"], "ph": ["F"], "qu": ["K V"], "th": ["T"], "tz": ["T S"],
    "ei": ["AY1"], "ai": ["AY1"], "ey": ["AY1", "EY1"], "ay": ["AY1", "EY1"], "au": ["AW1"],
    "eu": ["OY1"], "äu": ["OY1"], "ie": ["IY1"], "ee": ["EY1", "IY1"], "oo": ["UW1", "OW1"],
    "ou": ["UW1", "AW1"], "er$": ["ER0", "AH0"], "e$": ["AH0", "EY1"],
    "o$": ["OW1", "AO1", "OW0", "AH0 L"],
    "a": ["AA1", "AE1", "EH1", "AH1"], "ä": ["EH1"], "e": ["EH1", "EY1", "AH0"],
    "i": ["IY1", "IH1"], "o": ["AO1", "AH0", "OW1"], "ö": ["ER1"], "u": ["UW1", "Y UW1"],
    "ü": ["Y UW1", "UW1"], "y": ["IY1", "AY1"],
    "b": ["B"], "c": ["K"], "d": ["D"], "f": ["F"], "g": ["G"], "h": ["HH"], "j": ["Y", "JH"],
    "k": ["K"], "l": ["L"], "m": ["M"], "n": ["N"], "p": ["P"], "q": ["K"], "r": ["R"],
    "s": ["S", "Z"], "ß": ["S"], "t": ["T"], "v": ["V", "F"], "w": ["V", "W"], "x": ["K S"],
    "z": ["T S", "Z"], "$": [""],
  ]

  static func variants(of words: [String]) -> [String]? {
    var parts: [[String]] = []
    var last: Character?
    for word in words {
      guard var sounds = parse(word), let first = word.first else { return nil }
      if let last, vowels.contains(last), vowels.contains(first) { sounds[0] = merged(sounds[0]) }
      parts += sounds
      last = word.last
    }
    return combine(parts)
  }

  private static let vowels = Set("aeiouyäöü")

  /// Speakers run two vowels together, as in "Hey Axo".
  private static func merged(_ sounds: [String]) -> [String] { ["", "AY1"] + sounds }

  private static func parse(_ word: String) -> [[String]]? {
    let single = word.replacingOccurrences(
      of: #"([bcdfghjklmnpqrstvwxz])\1"#, with: "$1", options: .regularExpression)
    var rest = Substring(single + "$")
    var result: [[String]] = []
    while !rest.isEmpty {
      let match = (1...4).reversed().lazy.map { String(rest.prefix($0)) }.first { table[$0] != nil }
      guard let match, let sounds = table[match] else { return nil }
      result.append(sounds)
      rest = rest.dropFirst(match.count)
    }
    return result
  }

  /// Drop the least likely sounds first until the search stays small.
  private static func combine(_ parts: [[String]]) -> [String] {
    var parts = parts
    for width in (1...3).reversed()
    where parts.reduce(1.0, { $0 * Double($1.count) }) > Double(limit) {
      parts = parts.map { Array($0.prefix(width)) }
    }
    return parts.reduce([""]) { lines, sounds in
      lines.flatMap { line in
        sounds.map { [line, $0].filter { !$0.isEmpty }.joined(separator: " ") }
      }
    }
  }
}
