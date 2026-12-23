import Foundation
import HyprAvatarControl

/// A word that was recognized in a recording.
package struct HeardWord: Sendable {
  let text: String
  let span: Span
}

/// Finds out when each written word is spoken.
enum WordTimes {
  /// The listener begins a word up to this many seconds before or after the pause in front of it.
  private static let (early, late) = (0.05, 0.2)

  /// One time for every word of the sentence. Nothing if less than half of them was understood.
  static func of(_ sentence: String, heard: [HeardWord], pauses: [Span]) -> [Span]? {
    let words = sentence.split(separator: " ").map(String.init)
    let anchors = anchors(words.map(plain), heard.map { plain($0.text) })
    guard let first = heard.first, let last = heard.last, anchors.count * 2 >= words.count else {
      return nil
    }
    var spans: [Span] = []
    var end = first.span.start
    for anchor in anchors {
      let span = heard[anchor.heard].span
      spans += share(words[spans.count..<anchor.written], from: end, to: span.start)
      spans.append(span)
      end = span.end
    }
    spans += share(words[spans.count...], from: end, to: last.span.end)
    return pauses.reduce(into: spans, leaveOut)
  }

  /// Only letters and digits count, because the listener has its own punctuation.
  private static func plain(_ word: String) -> String {
    word.lowercased().filter { $0.isLetter || $0.isNumber }
  }

  /// The words that were heard as they are written, in the same order.
  private static func anchors(_ written: [String], _ heard: [String]) -> [(
    written: Int, heard: Int
  )] {
    var (missing, additional) = (Set<Int>(), Set<Int>())
    for change in heard.difference(from: written) {
      switch change {
      case .remove(let offset, _, _): missing.insert(offset)
      case .insert(let offset, _, _): additional.insert(offset)
      }
    }
    return zip(
      written.indices.filter { !missing.contains($0) },
      heard.indices.filter { !additional.contains($0) }
    ).map { ($0, $1) }
  }

  /// Words that were heard differently divide the time between their neighbours by their length.
  private static func share(_ words: ArraySlice<String>, from start: Double, to end: Double)
    -> [Span]
  {
    let letters = Double(words.reduce(0) { $0 + $1.count })
    var time = start
    return words.map { word in
      let span = Span(start: time, end: time + max(0, end - start) * Double(word.count) / letters)
      time = span.end
      return span
    }
  }

  /// The listener counts a pause to one of its neighbours. It ends the word before and the next one starts after it.
  private static func leaveOut(_ spans: inout [Span], _ pause: Span) {
    let next = spans.firstIndex {
      $0.start > pause.start - early && $0.start < pause.end + late && $0.end > pause.end
    }
    if let next { spans[next] = Span(start: pause.end, end: spans[next].end) }
    let before = (next ?? spans.count) - 1
    guard before >= 0, next != nil || spans[before].end < pause.end + late else { return }
    let start = spans[before].start
    spans[before] = Span(start: start, end: max(start, min(spans[before].end, pause.start)))
  }
}
