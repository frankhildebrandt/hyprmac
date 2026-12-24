import Foundation

/// One piece of work of a watched project, no matter which service knows it.
struct WorkItem: Equatable, Sendable {
  /// Who has to act next, from left to right on the wall.
  enum Lane: CaseIterable, Sendable { case progress, review, you, done }

  /// The most urgent thing that somebody should know about it.
  enum Remark: Sendable {
    case buildFailed, conflict, changesRequested, reviewRequested, building, approved, ready
  }

  let id: String
  let title: String
  let lane: Lane
  var remark: Remark?
  let updated: Date
  /// The last review by somebody else.
  var reviewed: Date?
}
