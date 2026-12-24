import Foundation
import Testing

@testable import HyprAvatarApp

private let now = GitHubFixture.now

private func ticket(_ id: String, _ lane: WorkItem.Lane = .progress) -> WorkItem {
  WorkItem(
    id: id, title: "Green tea", lane: lane, updated: .distantPast, status: "Tasting", source: .jira)
}

private func pull(
  _ id: String, _ lane: WorkItem.Lane, _ remark: WorkItem.Remark? = nil, of ticket: String? = nil
) -> WorkItem {
  WorkItem(id: id, title: "Pull", lane: lane, remark: remark, updated: now, ticket: ticket)
}

private func join(_ tickets: [WorkItem], _ pulls: [WorkItem]) -> [WorkItem] {
  WorkLink.join(WorkReport(items: tickets), WorkReport(items: pulls)).items
}

@Test(arguments: [
  ("TEA-12: Add lemon", "main", "TEA-12"), ("Add lemon", "feature/tea-12-lemon", "TEA-12"),
  ("Add lemon (CUP-3)", "TEA-12", "CUP-3"), ("Add lemon", "ann_TEA-12", "TEA-12"),
  ("GREENTEA-12", "main", nil), ("TEA-", "COFFEE-1", nil), ("Add lemon", "main", nil),
])
func aPullRequestNamesItsTicketInTheTitleOrTheBranch(
  _ title: String, _ branch: String, _ ticket: String?
) {
  #expect(WorkLink.ticket(in: [title, branch], of: ["TEA", "CUP"]) == ticket)
}

@Test func withoutJiraNoTextNamesATicket() {
  #expect(WorkLink.ticket(in: ["TEA-12"], of: []) == nil)
}

@Test func gitHubTellsWhichTicketAPullRequestBelongsTo() throws {
  let data = GitHubFixture.answer(
    open: [GitHubFixture.pull(1, branch: "tea-12-lemon")],
    merged: [GitHubFixture.merged(2, at: now, branch: "TEA-13")])
  let items = try GitHubAnswer(data).report(now: now, jira: ["TEA"]).items
  #expect(items.map(\.ticket) == ["TEA-12", "TEA-13"])
}

/// The ticket knows what it is about, the pull request knows who has to act.
@Test func aTicketAndItsPullRequestAreOneTask() throws {
  let items = join([ticket("TEA-1")], [pull("#7", .you, .buildFailed, of: "TEA-1")])
  let item = try #require(items.first)
  #expect(items.count == 1 && item.id == "TEA-1" && item.title == "Green tea")
  #expect(item.lane == .you && item.remark == .buildFailed && item.pulls == ["#7"])
  #expect(item.source == .github && item.updated == now)
}

@Test func theMostUrgentPullRequestSpeaksForTheTicket() throws {
  let items = join(
    [ticket("TEA-1")],
    [
      pull("#6", .review, .building, of: "TEA-1"), pull("#7", .you, .ready, of: "TEA-1"),
      pull("#8", .you, .conflict, of: "TEA-1"), pull("#9", .progress, of: "TEA-1"),
    ])
  let item = try #require(items.first)
  #expect(items.count == 1 && item.lane == .you && item.remark == .conflict)
  #expect(item.pulls.first == "#8" && Set(item.pulls) == ["#6", "#7", "#8", "#9"])
}

/// Merged is not finished: Jira says when a ticket is done.
@Test func afterTheMergeTheTicketSpeaksForItself() {
  let items = join([ticket("TEA-1")], [pull("#7", .done, of: "TEA-1")])
  #expect(items == [ticket("TEA-1")])
}

@Test func anOpenPullRequestKeepsAFinishedTicketOpen() {
  let items = join([ticket("TEA-1", .done)], [pull("#7", .review, of: "TEA-1")])
  #expect(items.map(\.lane) == [.review])
}

@Test func whateverHasNoPartnerStaysAsItIs() {
  let pulls = [pull("#7", .you), pull("#8", .you, of: "TEA-99")]
  #expect(Set(join([ticket("TEA-1")], pulls).map(\.id)) == ["TEA-1", "#7", "#8"])
}
