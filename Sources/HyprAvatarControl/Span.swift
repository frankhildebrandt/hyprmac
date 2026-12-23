/// A part of the time, in seconds.
package struct Span: Codable, Equatable, Sendable {
  package let start: Double
  package let end: Double

  package init(start: Double, end: Double) { (self.start, self.end) = (start, end) }

  func moved(by seconds: Double) -> Span { Span(start: start + seconds, end: end + seconds) }
}
