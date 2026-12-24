import Foundation

/// The name of a prepared movie also tells how long it runs.
package enum MovieSource {
  package static let type = "clip"

  package static func name(_ id: String, seconds: Double) -> String {
    "\(id)-\(Int((seconds * 1000).rounded())).\(type)"
  }

  static func seconds(_ source: String) -> Double? {
    source.wholeMatch(of: /.+-([0-9]+)\.clip/).flatMap { Double($0.1) }.map { $0 / 1000 }
  }
}

/// The name of a prepared song also tells how long it lasts.
package enum SongSource {
  package static let type = "wave"

  package static func name(_ id: String, seconds: Double) -> String {
    "\(id)-\(Int((seconds * 1000).rounded())).\(type)"
  }

  static func seconds(_ source: String) -> Double? {
    source.wholeMatch(of: /.+-([0-9]+)\.wave/).flatMap { Double($0.1) }.map { $0 / 1000 }
  }
}

extension Display {
  /// How long the shown movie runs.
  package var movieSeconds: Double? { card == nil ? MovieSource.seconds(source) : nil }
}
