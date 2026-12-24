import Foundation
import HyprAvatarControl
import HyprConfig
import HyprIPC
import Testing

@testable import HyprAvatarApp

private let now = GitHubFixture.now
private let wall = ProjectWall(project: "Tea", text: AppText(.en))

/// The first of these numbers has changed last.
private func items(_ lane: WorkItem.Lane, _ numbers: Int...) -> [WorkItem] {
  numbers.enumerated().map { rank, number in
    WorkItem(
      id: "#\(number)", title: "Pull", lane: lane,
      updated: now.addingTimeInterval(-60.0 * Double(rank)))
  }
}

private func draw(
  _ report: WorkReport, taken: Date = now, isStale: Bool = false, news: String? = nil
) throws -> (card: Card, focus: Int) {
  let feed = WorkFeed(report, taken: taken, isStale: isStale, news: news)
  let fields = wall.display([.github: feed], now: now)
  let display = try DisplayPatch(Wire.encode(fields)).applied(to: nil, sources: [], side: .right)
  return (try #require(display.card), display.focus ?? 0)
}

private func numbers(_ card: Card) -> [String] {
  (card.board?.entries ?? []).map { String($0.text.prefix { $0 != " " }) }
}

@Test func theWallHasFourLanesAndTheTimeOfItsNews() throws {
  let report = WorkReport(items: items(.you, 2) + items(.done, 1))
  let card = try draw(report).card
  #expect(card.title == "Tea")
  #expect(card.board?.lanes == ["In Progress", "In Review", "Waiting for You", "Done"])
  #expect(card.board?.entries.map(\.lane) == ["Waiting for You", "Done"])
  let time = now.formatted(
    Date.FormatStyle(date: .omitted, time: .shortened, locale: Locale(identifier: "en")))
  #expect(card.text == "As of \(time)")
}

@Test func everyRemarkFitsBesideItsTask() throws {
  let remarks: [WorkItem.Remark] = [
    .buildFailed, .conflict, .changesRequested, .reviewRequested, .building, .approved, .ready,
  ]
  let list = remarks.enumerated().map {
    WorkItem(id: "#\($0)", title: "Pull", lane: .you, remark: $1, updated: now)
  }
  let entries = try #require(try draw(WorkReport(items: list)).card.board?.entries)
  #expect(Set(entries.compactMap(\.note)).count == remarks.count)
  #expect(entries.first { $0.text == "#0 Pull" }?.rating == .bad)
  #expect(entries.first { $0.text == "#6 Pull" }?.rating == .good)
}

/// Twelve tasks fit. No lane may push out another one completely, then what waits for the user counts most.
@Test func theMostImportantTasksGetThePlaces() throws {
  let report = WorkReport(
    items: items(.you, 1, 2, 3, 4, 5, 6, 7) + items(.review, 11, 12, 13, 14)
      + items(.progress, 21, 22, 23, 24) + items(.done, 31, 32), omitted: 5)
  let card = try draw(report).card
  #expect(
    Set(numbers(card)) == [
      "#1", "#2", "#3", "#4", "#11", "#12", "#13", "#21", "#22", "#23", "#31", "#32",
    ])
  #expect(card.text?.contains("10 more not shown") == true)
}

/// A push alone moves nothing on the wall.
@Test func theOrderFollowsTheNumbersAndNotTheTime() throws {
  let before = try draw(WorkReport(items: items(.you, 9, 10, 100))).card
  let after = try draw(WorkReport(items: items(.you, 100, 9, 10))).card
  #expect(numbers(before) == ["#100", "#10", "#9"] && before.source == after.source)
}

@Test func theFigurePointsAtTheNews() throws {
  let report = WorkReport(items: items(.you, 1, 2, 3, 4) + items(.done, 5))
  #expect(try draw(report).focus == 0)
  #expect(try draw(report, news: "#4").focus == 2)
}

/// Even with little recent activity the news gets a place.
@Test func theNewsIsAlwaysOnTheWall() throws {
  let many = WorkReport(items: items(.you, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13))
  let (card, focus) = try draw(many, news: "#13")
  #expect(numbers(card)[focus - 1] == "#13" && numbers(card).count == 12)
}

@Test func anOldStateNeverLooksCurrent() throws {
  let report = WorkReport(items: items(.done, 1))
  let old = now.addingTimeInterval(-100_000)
  let (fresh, stale) = (try draw(report).card, try draw(report, taken: old, isStale: true).card)
  let day = old.formatted(
    Date.FormatStyle(date: .abbreviated, time: .shortened, locale: Locale(identifier: "en")))
  #expect(stale.text == "No current data from GitHub (As of \(day))")
  #expect(stale.accent != nil && fresh.accent == nil)
  #expect(stale.board?.entries[0].rating == nil && fresh.board?.entries[0].rating == .good)
}

/// Whatever GitHub says stays current while Jira is silent.
@Test func onlyTheSilentServiceLosesItsColours() throws {
  let old = now.addingTimeInterval(-600)
  let ticket = WorkItem(
    id: "TEA-1", title: "Green", lane: .done, updated: old, status: "Served", source: .jira)
  let feeds: [WorkSource: WorkFeed] = [
    .github: WorkFeed(WorkReport(items: items(.done, 5)), taken: now),
    .jira: WorkFeed(WorkReport(items: [ticket]), taken: old, isStale: true),
  ]
  let fields = wall.display(feeds, now: now)
  let card = try #require(
    try DisplayPatch(Wire.encode(fields)).applied(to: nil, sources: [], side: .right).card)
  let style = Date.FormatStyle(
    date: .omitted, time: .shortened, locale: Locale(identifier: "en"))
  let (then, today) = (old.formatted(style), now.formatted(style))
  #expect(card.text == "No current data from Jira (As of \(then)) · As of \(today)")
  #expect(card.accent == nil)
  let entries = try #require(card.board?.entries)
  #expect(entries.map(\.text) == ["TEA-1 Green", "#5 Pull"])
  #expect(entries.map(\.rating) == [nil, .good])
  #expect(entries.map(\.note) == ["Served · \(then)", nil])
}

/// The number of the pull request leads to it, even beside a long name of its repository.
@Test func aTicketNamesItsPullRequest() throws {
  let repository = String(repeating: "tea", count: 20)
  let list = [("TEA-2", "#7"), ("TEA-1", "\(repository)#8")].map { id, pull in
    WorkItem(id: id, title: "Green", lane: .you, remark: .buildFailed, updated: now, pulls: [pull])
  }
  let entries = try #require(try draw(WorkReport(items: list)).card.board?.entries)
  #expect(entries.first?.note == "#7 Build failed")
  #expect(entries.last?.note?.count == 40)
}

/// The same card only gets another time, so that the stage stays calm.
@Test func anEmptyProjectHasNothingOpen() throws {
  let card = try draw(WorkReport()).card
  #expect(card.board == nil && card.items == ["Nothing open"])
  #expect(card.text?.hasPrefix("As of ") == true)
  let earlier = try draw(WorkReport(), taken: now.addingTimeInterval(-60)).card
  #expect(card.text != earlier.text && card.source == earlier.source)
}

@Test func aLongTitleEndsWithDots() throws {
  let item = WorkItem(
    id: "#1", title: String(repeating: "word ", count: 30), lane: .you, updated: now)
  let entry = try #require(try draw(WorkReport(items: [item])).card.board?.entries.first)
  #expect(entry.text.count <= 60 && entry.text.hasSuffix("…"))
}

/// The place on the wall belongs to the words that tell the tasks apart.
@Test(arguments: [
  ("fix(ldap): Encrypt", "#1 Encrypt"), ("feat!: Tea: green", "#1 Tea: green"),
  ("Tea time: now", "#1 Tea time: now"), ("fix: ", "#1 fix:"),
])
func thePrefixOfAConventionalCommitIsLeftOut(_ title: String, _ words: String) throws {
  let item = WorkItem(id: "#1", title: title, lane: .you, updated: now)
  #expect(try draw(WorkReport(items: [item])).card.board?.entries.first?.text == words)
}
