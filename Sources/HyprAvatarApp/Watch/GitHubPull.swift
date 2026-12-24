import Foundation

/// One open pull request and whom it waits for.
struct GitHubPull: Decodable {
  private struct User: Decodable { let login: String? }
  private struct List<Node: Decodable>: Decodable { let nodes: [Node] }
  private struct Request: Decodable { let requestedReviewer: User? }
  private struct Opinion: Decodable {
    let author: User?
    let state: String
  }
  private struct Review: Decodable {
    let author: User?
    let submittedAt: Date?
  }
  private struct Tip: Decodable {
    struct Commit: Decodable {
      struct Rollup: Decodable { let state: String }
      let statusCheckRollup: Rollup?
    }
    let commit: Commit
  }

  private let number: Int
  private let title: String
  private let headRefName: String
  private let isDraft: Bool
  private let mergeable: String
  private let updatedAt: Date
  private let author: User?
  private let reviewRequests: List<Request>
  private let latestOpinionatedReviews: List<Opinion>
  private let latestReviews: List<Review>
  private let commits: List<Tip>

  func item(in repository: String, viewer: String, jira: [String]) -> WorkItem {
    let remark = remark(for: viewer)
    return WorkItem(
      id: "\(repository)#\(number)", title: title, lane: lane(for: viewer, remark), remark: remark,
      updated: updatedAt,
      reviewed: latestReviews.nodes.filter { $0.author?.login != viewer }
        .compactMap(\.submittedAt).max(),
      ticket: WorkLink.ticket(in: [title, headRefName], of: jira))
  }

  /// The author acts on a problem, the reviewers on a request. Without either the author can merge.
  private func lane(for viewer: String, _ remark: WorkItem.Remark?) -> WorkItem.Lane {
    if isDraft { return .progress }
    let isMine = author?.login == viewer
    switch remark {
    case .reviewRequested: return .you
    case .buildFailed, .conflict, .changesRequested: return isMine ? .you : .progress
    case .building: return .review
    case .approved, .ready, nil: return isMine && reviewRequests.nodes.isEmpty ? .you : .review
    }
  }

  private func remark(for viewer: String) -> WorkItem.Remark? {
    let checks = commits.nodes.first?.commit.statusCheckRollup?.state
    if checks == "FAILURE" || checks == "ERROR" { return .buildFailed }
    if mergeable == "CONFLICTING" { return .conflict }
    if opinions.contains("CHANGES_REQUESTED") { return .changesRequested }
    if isDraft { return nil }
    if asked.contains(viewer) { return .reviewRequested }
    if checks == "PENDING" || checks == "EXPECTED" { return .building }
    if opinions.contains("APPROVED") { return .approved }
    return author?.login == viewer && reviewRequests.nodes.isEmpty ? .ready : nil
  }

  private var asked: [String] { reviewRequests.nodes.compactMap(\.requestedReviewer?.login) }

  /// Whoever is asked again has not seen the new changes yet.
  private var opinions: [String] {
    latestOpinionatedReviews.nodes
      .filter { opinion in !asked.contains { $0 == opinion.author?.login } }.map(\.state)
  }
}
