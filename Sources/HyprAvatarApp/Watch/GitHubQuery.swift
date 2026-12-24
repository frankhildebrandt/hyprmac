import HyprAvatarControl

/// One question for all repositories of a project. It only reads.
enum GitHubQuery {
  static func text(for plan: WatchPlan) -> String {
    let repositories = plan.repositories.enumerated().map { index, repository in
      let parts = repository.split(separator: "/")
      return #"r\#(index): repository(owner: "\#(parts[0])", name: "\#(parts[1])") { ...work }"#
    }
    return "query { viewer { login } " + repositories.joined(separator: " ") + " }\n" + work
  }

  private static let work = """
    fragment work on Repository {
      name
      open: pullRequests(states: OPEN, first: 50, orderBy: {field: UPDATED_AT, direction: DESC}) {
        totalCount
        nodes {
          number title headRefName isDraft mergeable updatedAt author { login }
          reviewRequests(first: 10) {
            nodes { requestedReviewer { ... on User { login } } }
          }
          latestOpinionatedReviews(first: 10) { nodes { author { login } state } }
          latestReviews(first: 10) { nodes { author { login } submittedAt } }
          commits(last: 1) { nodes { commit { statusCheckRollup { state } } } }
        }
      }
      merged: pullRequests(
        states: MERGED, first: 10, orderBy: {field: UPDATED_AT, direction: DESC}
      ) {
        nodes { number title headRefName mergedAt }
      }
    }
    """
}
