/// The name of a prepared movie or song also tells how long it runs.
package enum TimedSource: String {
  case movie = "clip"
  case song = "wave"

  package func name(_ id: String, seconds: Double) -> String {
    "\(id)-\(Int((seconds * 1000).rounded())).\(rawValue)"
  }

  func seconds(_ source: String) -> Double? {
    let match = source.wholeMatch(of: /.+-([0-9]+)\.([a-z]+)/)
    return match.flatMap { $0.2 == rawValue ? Double($0.1) : nil }.map { $0 / 1000 }
  }
}

extension Display {
  /// How long the shown movie runs.
  package var movieSeconds: Double? { card == nil ? TimedSource.movie.seconds(source) : nil }
}
