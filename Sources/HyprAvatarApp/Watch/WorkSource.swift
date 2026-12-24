import Foundation
import HyprAvatarControl

/// A service that knows the work of a project.
package enum WorkSource: String, CaseIterable, Sendable {
  case github = "GitHub"

  /// Sends a question and waits for the answer.
  package typealias Service = @Sendable (WorkSource, String) throws -> Data

  /// The question for everything that the wall needs. It only reads.
  func question(for plan: WatchPlan) -> String {
    switch self {
    case .github: GitHubQuery.text(for: plan)
    }
  }

  func report(_ answer: Data, now: Date) throws -> WorkReport {
    switch self {
    case .github: try GitHubAnswer(answer).report(now: now)
    }
  }
}
