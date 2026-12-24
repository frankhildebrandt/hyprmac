/// What a service answered. A long list does not arrive completely.
struct WorkReport: Equatable, Sendable {
  var items: [WorkItem] = []
  /// Open work beyond the end of the list.
  var omitted = 0

  /// The task that deserves a look: its build has just failed, or somebody has reviewed it.
  func news(since last: WorkReport) -> String? {
    let known = Dictionary(last.items.map { ($0.id, $0) }) { first, _ in first }
    let changed = items.compactMap { item in known[item.id].map { (old: $0, new: item) } }
    let failed = changed.first { $0.new.remark == .buildFailed && $0.old.remark != .buildFailed }
    let reviewed = changed.first {
      $0.new.reviewed ?? .distantPast > $0.old.reviewed ?? .distantPast
    }
    return (failed ?? reviewed)?.new.id
  }
}
