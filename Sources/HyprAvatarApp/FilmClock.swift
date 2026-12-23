import Foundation

/// The time of a film. It stands still until somebody moves it on to the next work.
@MainActor final class FilmClock: StageClock {
  private struct Work {
    let due: Double
    /// Of two works for the same moment the older one comes first.
    let number: Int
    let run: @MainActor () -> Void
  }

  /// Seconds since the beginning of the film.
  private(set) var seconds = 0.0
  private let start = Date(timeIntervalSinceReferenceDate: 0)
  private var works: [String: Work] = [:]
  private var count = 0

  var now: Date { start.addingTimeInterval(seconds) }

  func set(_ name: String, after seconds: Double, _ work: @escaping @MainActor () -> Void) {
    count += 1
    works[name] = Work(due: self.seconds + seconds, number: count, run: work)
  }

  func cancel(_ name: String) { works[name] = nil }

  /// Move on to the next work and do it. The answer tells whether there was one until that time.
  @discardableResult func step(until end: Double = .infinity) -> Bool {
    let next = works.min { ($0.value.due, $0.value.number) < ($1.value.due, $1.value.number) }
    guard let (name, work) = next, work.due <= end else { return false }
    works[name] = nil
    seconds = work.due
    work.run()
    return true
  }
}
