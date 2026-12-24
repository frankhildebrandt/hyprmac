import Foundation

/// One piece of work of a watched project, no matter which service knows it.
struct WorkItem: Equatable, Sendable {
  /// Who has to act next, from left to right on the wall.
  enum Lane: CaseIterable, Sendable {
    case progress, review, you, done

    /// What waits for the user counts most.
    static let byUrgency: [Lane] = [.you, .review, .progress, .done]
  }

  /// The most urgent thing that somebody should know about it, the most urgent one first.
  enum Remark: Int, Sendable {
    case buildFailed, conflict, changesRequested, reviewRequested, building, approved, ready
  }

  let id: String
  let title: String
  let lane: Lane
  var remark: Remark?
  let updated: Date
  /// The last review by somebody else.
  var reviewed: Date?
  /// The Jira ticket that a pull request names.
  var ticket: String?
  /// The open pull requests of a ticket. The first one says who has to act.
  var pulls: [String] = []
  /// The state of a ticket in the words of its project.
  var status: String?
  /// Whoever knows the lane and the remark.
  var source = WorkSource.github

  /// Whether a task or one of its pull requests has this name.
  func concerns(_ id: String?) -> Bool { id.map { self.id == $0 || pulls.contains($0) } ?? false }
}
