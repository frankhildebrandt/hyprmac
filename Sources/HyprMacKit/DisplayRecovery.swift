/// Only complete readings that agree across the settling interval may replace a live layout.
struct DisplayRecovery {
  typealias Instant = ContinuousClock.Instant
  private(set) var confirmed: DisplaySnapshot?
  private var candidate: DisplaySnapshot?
  private var since: Instant?
  private var settling = false

  private(set) var sleeping = false
  private var resumeAfter: Instant?

  mutating func sleep() {
    sleeping = true
    invalidate()
  }

  mutating func wake(at now: Instant = .now) {
    sleeping = false
    resumeAfter = now + .seconds(5)
    invalidate()
  }

  mutating func invalidate() {
    settling = true
    candidate = nil
    since = nil
  }

  mutating func accept(_ reading: DisplaySnapshot?, at now: Instant = .now) -> Bool {
    guard !sleeping, resumeAfter.map({ now >= $0 }) ?? true else { return false }
    resumeAfter = nil
    guard let reading else {
      invalidate()
      return false
    }
    if settling || (confirmed != nil && confirmed != reading) {
      guard candidate == reading, let since else {
        settling = true
        candidate = reading
        self.since = now
        return false
      }
      guard now - since >= .milliseconds(250) else { return false }
    }
    confirmed = reading
    settling = false
    candidate = nil
    since = nil
    return true
  }
}
