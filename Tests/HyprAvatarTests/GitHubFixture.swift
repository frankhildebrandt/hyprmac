import Foundation
import HyprIPC
import Synchronization

@testable import HyprAvatarApp

/// An answer of GitHub for one repository. The viewer is called me.
enum GitHubFixture {
  static let now = Date(timeIntervalSince1970: 1_798_146_000)

  static func answer(open: [String] = [], merged: [String] = [], total: Int? = nil) -> Data {
    Data(
      #"""
      {"data":{"viewer":{"login":"me"},"r0":{"name":"tea",
      "open":{"totalCount":\#(total ?? open.count),"nodes":[\#(open.joined(separator: ","))]},
      "merged":{"nodes":[\#(merged.joined(separator: ","))]}}}}
      """#.utf8)
  }

  static func pull(
    _ number: Int, by author: String = "me", draft: Bool = false, checks: String? = "SUCCESS",
    mergeable: String = "MERGEABLE", asks: [String] = [], opinions: [(String, String)] = [],
    reviews: [(String, Date)] = [], updated: Date = now, title: String? = nil,
    branch: String = "main"
  ) -> String {
    let asked = asks.map { #"{"requestedReviewer":{"login":"\#($0)"}}"# }
    let opinions = opinions.map { #"{"author":{"login":"\#($0)"},"state":"\#($1)"}"# }
    let reviews = reviews.map {
      #"{"author":{"login":"\#($0)"},"submittedAt":"\#($1.ISO8601Format())"}"#
    }
    let rollup = checks.map { #"{"state":"\#($0)"}"# } ?? "null"
    return #"""
      {"number":\#(number),"title":"\#(title ?? "Pull \(number)")","headRefName":"\#(branch)","isDraft":\#(draft),"mergeable":"\#(mergeable)",
      "updatedAt":"\#(updated.ISO8601Format())","author":{"login":"\#(author)"},
      "reviewRequests":{"nodes":[\#(asked.joined(separator: ","))]},
      "latestOpinionatedReviews":{"nodes":[\#(opinions.joined(separator: ","))]},
      "latestReviews":{"nodes":[\#(reviews.joined(separator: ","))]},
      "commits":{"nodes":[{"commit":{"statusCheckRollup":\#(rollup)}}]}}
      """#
  }

  static func merged(_ number: Int, at date: Date, branch: String = "main") -> String {
    #"{"number":\#(number),"title":"Pull \#(number)","headRefName":"\#(branch)","mergedAt":"\#(date.ISO8601Format())"}"#
  }
}

/// Answers like GitHub or Jira. Without an answer it cannot be reached.
final class FakeService: Sendable {
  private let state = Mutex<(answer: Data?, questions: Int)>((nil, 0))

  init(_ answer: Data? = nil) { self.answer = answer }

  var answer: Data? {
    get { state.withLock(\.answer) }
    set { state.withLock { $0.answer = newValue } }
  }
  var questions: Int { state.withLock(\.questions) }

  func ask(_ query: String) throws -> Data {
    try state.withLock {
      $0.questions += 1
      guard let answer = $0.answer else { throw CommandError("offline") }
      return answer
    }
  }
}

extension WorkFeed {
  /// A service that has just said this. Somebody has reviewed the news since the answer before.
  init(_ report: WorkReport, taken: Date, isStale: Bool = false, news: String? = nil) {
    self.init()
    arrive(.success(report), asked: taken)
    var report = report
    if let index = report.items.firstIndex(where: { $0.id == news }) {
      report.items[index].reviewed = taken
      arrive(.success(report), asked: taken)
    }
    for _ in 0..<(isStale ? 2 : 0) { arrive(.failure(CommandError("offline")), asked: taken) }
  }
}
