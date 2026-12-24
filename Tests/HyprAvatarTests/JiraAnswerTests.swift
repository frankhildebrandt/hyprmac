import Foundation
import HyprIPC
import Testing

@testable import HyprAvatarApp

@Test func aTicketKeepsItsKeyItsTitleAndTheWordsOfItsProject() throws {
  let data = JiraFixture.answer([JiraFixture.ticket("TEA-7", status: "Tasting")])
  let item = try #require(try JiraAnswer(data).report.items.first)
  #expect(item.id == "TEA-7" && item.title == "Ticket TEA-7")
  #expect(item.lane == .progress && item.status == "Tasting" && item.source == .jira)
}

@Test func aFinishedTicketIsDone() throws {
  let data = JiraFixture.answer([JiraFixture.ticket("TEA-7", status: "Served", category: "done")])
  let item = try #require(try JiraAnswer(data).report.items.first)
  #expect(item.lane == .done)
}

/// Jira sends the ticket that changed last first and tells no times.
@Test func theTicketThatChangedLastCountsAsTheNewest() throws {
  let data = JiraFixture.answer([JiraFixture.ticket("TEA-1"), JiraFixture.ticket("TEA-2")])
  let items = try JiraAnswer(data).report.items
  #expect(items.map(\.id) == ["TEA-1", "TEA-2"])
  #expect(try #require(items.first).updated >= #require(items.last).updated)
}

@Test(arguments: ["[null]", "null", "{}", "Sign in first", #"[{"key":"TEA-1","fields":null}]"#])
func anUnknownAnswerOfJiraIsNoEmptyProject(_ answer: String) {
  let error = #expect(throws: CommandError.self) { try JiraAnswer(Data(answer.utf8)) }
  #expect(error?.message == "Jira sent an unknown answer")
}

@Test func nothingToDoIsAnAnswerToo() throws {
  #expect(try JiraAnswer(Data("[]".utf8)).report.items.isEmpty)
}

/// Whatever nobody has begun yet stays out, and finished tickets leave after a day.
@Test func theQuestionNamesAllProjectsAndLeavesTheBacklogOut() {
  let question = JiraAnswer.question(for: ["TEA", "CUP"])
  #expect(question.contains(#"project in ("TEA", "CUP")"#))
  #expect(question.contains(#"statusCategory = "In Progress""#))
  #expect(question.contains("statusCategoryChangedDate >= -1d"))
  #expect(question.hasSuffix("ORDER BY updated DESC"))
}
