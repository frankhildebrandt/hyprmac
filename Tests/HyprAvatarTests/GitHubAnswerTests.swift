import Foundation
import HyprIPC
import Testing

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
    reviews: [(String, Date)] = [], updated: Date = now
  ) -> String {
    let asked = asks.map { #"{"requestedReviewer":{"login":"\#($0)"}}"# }
    let opinions = opinions.map { #"{"author":{"login":"\#($0)"},"state":"\#($1)"}"# }
    let reviews = reviews.map {
      #"{"author":{"login":"\#($0)"},"submittedAt":"\#($1.ISO8601Format())"}"#
    }
    let rollup = checks.map { #"{"state":"\#($0)"}"# } ?? "null"
    return #"""
      {"number":\#(number),"title":"Pull \#(number)","isDraft":\#(draft),"mergeable":"\#(mergeable)",
      "updatedAt":"\#(updated.ISO8601Format())","author":{"login":"\#(author)"},
      "reviewRequests":{"nodes":[\#(asked.joined(separator: ","))]},
      "latestOpinionatedReviews":{"nodes":[\#(opinions.joined(separator: ","))]},
      "latestReviews":{"nodes":[\#(reviews.joined(separator: ","))]},
      "commits":{"nodes":[{"commit":{"statusCheckRollup":\#(rollup)}}]}}
      """#
  }

  static func merged(_ number: Int, at date: Date) -> String {
    #"{"number":\#(number),"title":"Pull \#(number)","mergedAt":"\#(date.ISO8601Format())"}"#
  }
}

private let now = GitHubFixture.now

private func item(_ pull: String) throws -> WorkItem {
  try #require(GitHubAnswer(GitHubFixture.answer(open: [pull])).report(now: now).items.first)
}

@Test(arguments: [
  (GitHubFixture.pull(1, draft: true), WorkItem.Lane.progress, nil as WorkItem.Remark?),
  (GitHubFixture.pull(1, draft: true, checks: "FAILURE"), .progress, .buildFailed),
  (GitHubFixture.pull(1), .you, .ready),
  (GitHubFixture.pull(1, checks: nil), .you, .ready),
  (GitHubFixture.pull(1, checks: "ERROR"), .you, .buildFailed),
  (GitHubFixture.pull(1, mergeable: "CONFLICTING"), .you, .conflict),
  (GitHubFixture.pull(1, checks: "PENDING"), .review, .building),
  (GitHubFixture.pull(1, asks: ["ann"]), .review, nil),
  (GitHubFixture.pull(1, opinions: [("ann", "CHANGES_REQUESTED")]), .you, .changesRequested),
  (GitHubFixture.pull(1, opinions: [("ann", "APPROVED")]), .you, .approved),
  (GitHubFixture.pull(1, asks: ["bob"], opinions: [("ann", "APPROVED")]), .review, .approved),
])
func myPullRequestWaitsForWhoeverActsNext(
  _ pull: String, _ lane: WorkItem.Lane, _ remark: WorkItem.Remark?
) throws {
  let item = try item(pull)
  #expect(item.lane == lane && item.remark == remark)
}

@Test(arguments: [
  (GitHubFixture.pull(1, by: "ann"), WorkItem.Lane.review, nil as WorkItem.Remark?),
  (GitHubFixture.pull(1, by: "ann", asks: ["me"]), .you, .reviewRequested),
  (GitHubFixture.pull(1, by: "ann", draft: true, asks: ["me"]), .progress, nil),
  (GitHubFixture.pull(1, by: "ann", checks: "FAILURE"), .progress, .buildFailed),
  (
    GitHubFixture.pull(1, by: "ann", opinions: [("me", "CHANGES_REQUESTED")]), .progress,
    .changesRequested
  ),
  (GitHubFixture.pull(1, by: "ann", opinions: [("bob", "APPROVED")]), .review, .approved),
])
func aPullRequestOfSomebodyElseWaitsForMeOnlyIfAsked(
  _ pull: String, _ lane: WorkItem.Lane, _ remark: WorkItem.Remark?
) throws {
  let item = try item(pull)
  #expect(item.lane == lane && item.remark == remark)
}

/// Whoever is asked again has not seen the new changes yet.
@Test func anOldObjectionEndsWithTheNextRequest() throws {
  let item = try item(
    GitHubFixture.pull(1, asks: ["ann"], opinions: [("ann", "CHANGES_REQUESTED")]))
  #expect(item.lane == .review && item.remark == nil)
}

@Test func theLastReviewBySomebodyElseCounts() throws {
  let early = now.addingTimeInterval(-600)
  let late = now.addingTimeInterval(-60)
  let item = try item(
    GitHubFixture.pull(1, reviews: [("ann", early), ("bob", late), ("me", now)]))
  #expect(item.reviewed == late)
}

@Test func onlyWorkOfTheLastDayIsDone() throws {
  let answer = GitHubFixture.answer(merged: [
    GitHubFixture.merged(7, at: now.addingTimeInterval(-3600)),
    GitHubFixture.merged(6, at: now.addingTimeInterval(-90_000)),
  ])
  let items = try GitHubAnswer(answer).report(now: now).items
  #expect(items.map(\.title) == ["Pull 7"] && items.map(\.lane) == [.done])
}

@Test func aLongListTellsWhatIsMissing() throws {
  let answer = GitHubFixture.answer(open: [GitHubFixture.pull(1)], total: 61)
  #expect(try GitHubAnswer(answer).report(now: now).omitted == 60)
}

@Test func onlySeveralRepositoriesNeedTheirNames() throws {
  #expect(try item(GitHubFixture.pull(12)).id == "#12")
  let answer = String(decoding: GitHubFixture.answer(open: [GitHubFixture.pull(12)]), as: UTF8.self)
    .replacing(
      #""viewer""#,
      with:
        #""r1":{"name":"cup","open":{"totalCount":0,"nodes":[]},"merged":{"nodes":[]}},"viewer""#)
  #expect(try GitHubAnswer(Data(answer.utf8)).report(now: now).items.map(\.id) == ["tea#12"])
}

/// A deleted account leaves its pull request behind.
@Test func anAuthorMayBeMissing() throws {
  let pull = GitHubFixture.pull(1).replacing(#""author":{"login":"me"}"#, with: #""author":null"#)
  #expect(try item(pull).lane == .review)
}

@Test func anUnknownAnswerIsAnError() {
  #expect(throws: CommandError.self) { try GitHubAnswer(Data("[]".utf8)) }
}
