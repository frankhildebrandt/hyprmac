import Foundation
import HyprAvatarControl
import HyprIPC
import Testing

private func plan(_ markdown: String) throws -> Deck {
  try DeckPlan(TalkFile.expanded(#"{"file":"/talks/year.md"}"#) { _ in markdown })
    .deck(pages: [], side: .right) { $0 }
}

private func card(_ markdown: String) throws -> Card? {
  try plan(markdown).slides.first?.display?.card
}

@Test(arguments: [
  ("- Phase 1\n  - [x] Design\n- Phase 2\n  - [ ] Ship", ["Phase 1", "Design", "Phase 2", "Ship"]),
  ("- [ ] Release\n  - [x] Test\n  - with care", ["Release", "Test: with care"]),
])
func aTaskKeepsItsStateBelowAnotherPoint(_ list: String, _ steps: [String]) throws {
  let card = try card(list)
  #expect(card?.steps?.map(\.text) == steps)
  #expect(card?.steps?[1].state == .done)
}

@Test(arguments: [
  ("# Array<Element> and Set<T>", "Array<Element> and Set<T>"),
  ("# avatar <command>", "avatar <command>"), ("# If a<b and c>d", "If a<b and c>d"),
  ("# A <b class=\"x\">bold</b> <span>word</span>", "A bold word"),
])
func onlyTagsOfHTMLDisappear(_ markdown: String, _ title: String) throws {
  #expect(try card(markdown)?.title == title)
}

@Test func aPictureCanBeAnHTMLTag() throws {
  let slides = try plan("<img width=\"300\" src=\"a.png\" />").slides
  #expect(slides.first?.display?.source == "/talks/a.png")
}

@Test func aCommentAtTheEndOfALineIsStillAComment() throws {
  let slide = try #require(
    try plan(
      "# Hi <!-- slowly -->\n- one <!-- say: Hello -->\n<!-- wait --> \n  - `<!--` detail\n- two"
    ).slides.first)
  #expect(slide.say == "Hello" && slide.notes == "slowly\nwait")
  #expect(slide.display?.card?.title == "Hi")
  #expect(slide.display?.card?.items == ["one: <!-- detail", "two"])
  #expect(try card("<!-- a --> Hello")?.text == "Hello")
}

@Test func detailsThatAreTooLongForOneLineBecomePoints() throws {
  let detail = String(repeating: "x", count: 60)
  let list = "1. One\n" + (1...3).map { _ in "   - \(detail)\n" }.joined() + "2. Two"
  #expect(try card(list)?.items == ["One", detail, detail, detail, "Two"])
  let tasks = "- [x] One\n  - \(detail)\n  - \(detail)"
  #expect(try card(tasks)?.steps?.map(\.state) == [.done, .done, .done])
}

@Test func aLongIntroductionAndBreaksInPointsStay() throws {
  let words = String(repeating: "word ", count: 90)
  #expect(try card(words + "\n- one  \n  two\n- three")?.items == ["one\ntwo", "three"])
}

@Test func textBetweenTwoListsHasNoPlace() {
  let error = #expect(throws: CommandError.self) { try plan("Pro:\n- a\n\nContra:\n- b") }
  #expect(error?.message.contains("between two lists") == true)
}

@Test func aFaultySlideDoesNotBlameTheOnesThatContinueIt() throws {
  let plan = try DeckPlan(
    #"{"slides":[{"file":"/a.png"},{"zoom":2},{"file":"/missing.png"},{"point":{"x":1,"y":1}}]}"#)
  let error = #expect(throws: CommandError.self) {
    try plan.deck(pages: [], side: .right) {
      if $0 == "/missing.png" { throw CommandError("Cannot read") }
      return $0
    }
  }
  #expect(error?.message == "In slide 3: Cannot read")
  let first = try DeckPlan(#"{"slides":[{"file":"/a.png"},{"zoom":2}]}"#)
  let only = #expect(throws: CommandError.self) {
    try first.deck(pages: [], side: .right) { _ in throw CommandError("Cannot read") }
  }
  #expect(only?.message == "In slide 1: Cannot read")
}
