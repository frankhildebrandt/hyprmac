import Foundation
import HyprIPC

/// The pull requests of all watched repositories, as GitHub sends them.
struct GitHubAnswer {
  private struct Reply: Decodable { let data: [String: Part] }

  /// The viewer and the repositories stand side by side in one object.
  private struct Part: Decodable {
    let login: String?
    let name: String?
    let open: List<GitHubPull>?
    let merged: List<Merged>?
  }

  private struct List<Node: Decodable>: Decodable {
    let totalCount: Int?
    let nodes: [Node]
  }

  private struct Merged: Decodable {
    let number: Int
    let title: String
    let headRefName: String
    let mergedAt: Date
  }

  /// How long finished work stays on the wall.
  private static let day = 86_400.0

  private let viewer: String
  private let repositories: [Part]

  init(_ data: Data) throws {
    let decoder = JSONDecoder()
    decoder.dateDecodingStrategy = .iso8601
    guard let parts = try? decoder.decode(Reply.self, from: data).data,
      let viewer = parts["viewer"]?.login
    else { throw CommandError("GitHub sent an unknown answer") }
    self.viewer = viewer
    repositories = parts.filter { $0.key != "viewer" }.sorted { $0.key < $1.key }.map(\.value)
  }

  /// The keys of the projects in Jira tell which words are tickets.
  func report(now: Date, jira: [String]) -> WorkReport {
    var report = WorkReport()
    for repository in repositories {
      let name = repositories.count > 1 ? repository.name ?? "" : ""
      let open = repository.open?.nodes ?? []
      report.items += open.map { $0.item(in: name, viewer: viewer, jira: jira) }
      report.items += (repository.merged?.nodes ?? [])
        .filter { now.timeIntervalSince($0.mergedAt) < Self.day }
        .map {
          WorkItem(
            id: "\(name)#\($0.number)", title: $0.title, lane: .done, updated: $0.mergedAt,
            ticket: WorkLink.ticket(in: [$0.title, $0.headRefName], of: jira))
        }
      report.omitted += (repository.open?.totalCount ?? 0) - open.count
    }
    return report
  }
}
