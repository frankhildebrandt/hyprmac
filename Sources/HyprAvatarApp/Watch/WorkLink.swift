import Foundation

/// Brings the tickets and the pull requests of a project together.
enum WorkLink {
  /// The first ticket of these projects that a text names. Branches often write it in small letters.
  static func ticket(in texts: [String], of projects: [String]) -> String? {
    guard !projects.isEmpty else { return nil }
    let pattern = "(?<![A-Za-z0-9])(\(projects.joined(separator: "|")))-[0-9]+"
    return texts.lazy.compactMap { text in
      text.range(of: pattern, options: [.regularExpression, .caseInsensitive]).map { text[$0] }
    }.first?.uppercased()
  }

  /// Everything that is known about a project. Nothing before the first answer.
  static func join(_ feeds: [WorkSource: WorkFeed]) -> WorkReport? {
    let reports = feeds.compactMapValues(\.last?.report)
    guard !reports.isEmpty else { return nil }
    return join(reports[.jira] ?? WorkReport(), reports[.github] ?? WorkReport())
  }

  /// A ticket and its pull requests become one task. Everything else stays as it is.
  static func join(_ tickets: WorkReport, _ pulls: WorkReport) -> WorkReport {
    let known = Set(tickets.items.map(\.id))
    let owned = Dictionary(grouping: pulls.items) { $0.ticket }
    return WorkReport(
      items: pulls.items.filter { !known.contains($0.ticket ?? "") }
        + tickets.items.map { join($0, owned[$0.id] ?? []) },
      omitted: tickets.omitted + pulls.omitted)
  }

  /// The ticket says what it is about, its most urgent open pull request says who has to act.
  private static func join(_ ticket: WorkItem, _ pulls: [WorkItem]) -> WorkItem {
    let open = pulls.filter { $0.lane != .done }.sorted { urgency($0) < urgency($1) }
    guard let first = open.first else { return ticket }
    return WorkItem(
      id: ticket.id, title: ticket.title, lane: first.lane, remark: first.remark,
      updated: open.map(\.updated).max() ?? first.updated,
      reviewed: pulls.compactMap(\.reviewed).max(), pulls: open.map(\.id))
  }

  private static func urgency(_ item: WorkItem) -> (Int, Int) {
    (WorkItem.Lane.byUrgency.firstIndex(of: item.lane) ?? .max, item.remark?.rawValue ?? .max)
  }
}
