import Foundation
import HyprAvatarControl

/// A service that knows the work of a project.
package enum WorkSource: String, CaseIterable, Sendable {
  case github = "GitHub"
  case jira = "Jira"

  /// Sends a question and waits for the answer.
  package typealias Service = @Sendable (WorkSource, String) throws -> Data

  /// The question for everything that the wall needs. It only reads. Not every project uses every service.
  func question(for plan: WatchPlan) -> String? {
    switch self {
    case .github: plan.repositories.isEmpty ? nil : GitHubQuery.text(for: plan)
    case .jira: plan.jira.isEmpty ? nil : JiraAnswer.question(for: plan.jira)
    }
  }

  func report(_ answer: Data, for plan: WatchPlan, now: Date) throws -> WorkReport {
    switch self {
    case .github: try GitHubAnswer(answer).report(now: now, jira: plan.jira)
    case .jira: try JiraAnswer(answer).report
    }
  }
}
