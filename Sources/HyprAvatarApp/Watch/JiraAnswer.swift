import Foundation
import HyprIPC

/// The tickets of a project, as Jira sends them.
struct JiraAnswer {
  private struct Ticket: Decodable {
    struct Fields: Decodable {
      let summary: String
      let status: Status
    }
    struct Status: Decodable {
      struct Category: Decodable { let key: String }
      let name: String
      let statusCategory: Category
    }
    let key: String
    let fields: Fields
  }

  private let tickets: [Ticket]

  /// Work that somebody does right now, and what was finished within a day. Nobody waits for the backlog.
  static func question(for projects: [String]) -> String {
    let keys = projects.map { "\"\($0)\"" }.joined(separator: ", ")
    return "project in (\(keys)) AND (statusCategory = \"In Progress\""
      + " OR statusCategory = Done AND statusCategoryChangedDate >= -1d) ORDER BY updated DESC"
  }

  init(_ data: Data) throws {
    guard let tickets = try? JSONDecoder().decode([Ticket].self, from: data) else {
      throw CommandError("Jira sent an unknown answer")
    }
    self.tickets = tickets
  }

  /// The tool tells no times, but the tickets that changed last come first.
  var report: WorkReport {
    WorkReport(
      items: tickets.map { ticket in
        let status = ticket.fields.status
        return WorkItem(
          id: ticket.key, title: ticket.fields.summary,
          lane: status.statusCategory.key == "done" ? .done : .progress, updated: .distantPast,
          status: status.name, source: .jira)
      })
  }
}
