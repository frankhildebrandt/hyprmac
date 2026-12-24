import Foundation
import HyprAvatarControl
import HyprConfig
import HyprIPC
import Testing

@testable import HyprAvatarApp

private let now = GitHubFixture.now
private let recap = WorkRecap(ProjectWall(project: "Tea", text: AppText(.en)))

private func item(
  _ id: String, _ lane: WorkItem.Lane, _ remark: WorkItem.Remark? = nil, reviewed: Date? = nil
) -> WorkItem {
  WorkItem(
    id: id, title: "Secret plan", lane: lane, remark: remark, updated: now, reviewed: reviewed)
}

/// The slides as the display would show them.
private func slides(
  _ items: [WorkItem], isStale: Bool = false
) throws -> [(card: Card, say: String)] {
  let feed = WorkFeed(WorkReport(items: items), taken: now, isStale: isStale)
  let plan = try DeckPlan(Wire.encode(try #require(recap.deck([.github: feed], now: now))))
  let deck = try plan.deck(pages: [], side: .right) { $0 }
  #expect(deck.isPlaying)
  return try deck.slides.map { slide in
    let card = try #require(slide.display?.card)
    return (card, slide.say ?? "")
  }
}

@Test func theRecapCountsThenNamesWhatIsDoneReviewedAndWaiting() throws {
  let hour = now.addingTimeInterval(-3600)
  let slides = try slides([
    item("#1", .done), item("#2", .done), item("#3", .review, reviewed: hour),
    item("#4", .you, .buildFailed),
  ])
  #expect(slides.map(\.card.title) == ["Tea", "Done", "New Reviews", "Waiting for You"])
  #expect(slides[0].card.tiles?.map(\.value) == [2, 1, 1, 1])
  #expect(slides[0].card.tiles?.last?.rating == .bad)
  #expect(slides[1].card.items == ["#2 Secret plan", "#1 Secret plan"])
  #expect(slides[2].card.items == ["#3 Secret plan"])
  #expect(slides[3].card.items == ["#4 Secret plan"])
}

/// The words go to Google, the display stays here.
@Test func theFigureSaysNoTitlesNumbersOrNames() throws {
  let slides = try slides([
    item("#1", .done), item("#3", .review, reviewed: now), item("#4", .you, .buildFailed),
  ])
  for word in ["Secret", "Tea", "GitHub", "Jira", "#"] {
    #expect(slides.allSatisfy { !$0.say.isEmpty && !$0.say.contains(word) })
  }
  #expect(slides.allSatisfy { !$0.say.contains(/[0-9]/) })
}

@Test func aQuietDayIsToldInOneSlide() throws {
  let old = now.addingTimeInterval(-100_000)
  let slides = try slides([item("#3", .review, reviewed: old)])
  #expect(slides.count == 1 && slides[0].card.tiles?.map(\.value) == [0, 0, 0, 0])
  #expect(slides[0].say == "Nothing new has happened since yesterday.")
}

@Test func aLongRecapTellsWhatIsMissing() throws {
  let card = try slides((1...11).map { item("#\($0)", .done) })[1].card
  #expect(card.items?.count == 8 && card.items?.first == "#11 Secret plan")
  #expect(card.text?.hasSuffix(" · 3 more not shown") == true)
}

/// Whoever hears the recap must know that it is old.
@Test func everySlideTellsTheAgeOfItsNews() throws {
  let slides = try slides([item("#1", .done)], isStale: true)
  #expect(slides.count == 2)
  #expect(slides.allSatisfy { $0.card.text?.hasPrefix("No current data from GitHub") == true })
}

@Test func withoutAnyAnswerThereIsNoRecap() {
  #expect(recap.deck([.github: WorkFeed()], now: now) == nil)
}

/// A ticket keeps the review of its pull request.
@Test func aReviewBelongsToTheTicketToo() {
  var pull = item("#7", .review, reviewed: now)
  pull.ticket = "TEA-1"
  let joined = WorkLink.join(
    WorkReport(items: [item("TEA-1", .progress)]), WorkReport(items: [pull]))
  #expect(joined.items.map(\.reviewed) == [now])
}
