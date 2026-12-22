/// SpeechAnalyzer revises the last phrase as more audio arrives.
package struct Transcript {
  private struct Segment {
    let time: Double
    let text: String
    let confirmed: Bool
  }

  private var segments = [Segment]()
  package init() {}

  package var final: String {
    segments.lazy.filter(\.confirmed).map(\.text).joined()
  }

  package mutating func receive(_ text: String, startingAt time: Double, confirmed: Bool) -> String
  {
    while let last = segments.last, last.time >= time { segments.removeLast() }
    segments.append(Segment(time: time, text: text, confirmed: confirmed))
    return segments.lazy.map(\.text).joined()
  }
}
