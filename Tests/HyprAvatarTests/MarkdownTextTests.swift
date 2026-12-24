import Foundation
import HyprAvatarControl
import HyprIPC
import Testing

/// The cards of a Markdown file as the display would show them.
private func cards(_ markdown: String) throws -> [Card] {
  try DeckPlan(TalkFile.expanded(#"{"file":"/talks/year.md"}"#) { _ in markdown })
    .deck(pages: [], side: .right) { $0 }.slides.compactMap(\.display?.card)
}

private func fault(_ markdown: String) -> String {
  let error = #expect(throws: CommandError.self) { try cards(markdown) }
  return error?.message ?? ""
}

@Test func twoOrThreePointsWithPointsOfTheirOwnBecomeColumns() throws {
  let card = try #require(
    try cards("# Roles\n- Driver\n  - types\n  - thinks *aloud*\n\n- Navigator\n  - looks ahead")
      .first)
  #expect(card.items == nil && card.columns?.map(\.title) == ["Driver", "Navigator"])
  #expect(
    card.columns?.map { $0.items.map(\.text) } == [["types", "thinks aloud"], ["looks ahead"]])
}

@Test(arguments: [
  ("- One\n  - a\n  - b\n- Two", ["One: a, b", "Two"]),
  ("1. One\n   - a\n2. Two:\n   - b", ["One: a", "Two: b"]),
  ("- One\n  - a\n    - b", ["One: a, b"]),
  ("  - One\n  - Two", ["One", "Two"]),
])
func otherPointsKeepTheirDetailsInOneLine(_ list: String, _ items: [String]) throws {
  #expect(try cards("# A\n" + list).first?.items == items)
}

@Test func textStaysAboveOrBelowTheContentAsItWasWritten() throws {
  let card = try #require(
    try cards("# A\nWe work in pairs.\nThat was new.\n\n- one\n- two\n\nSource: the team").first)
  #expect(card.lead == "We work in pairs. That was new.")
  #expect(card.text == "Source: the team" && card.items == ["one", "two"])
}

@Test func paragraphsAndHardBreaksBeginNewLines() throws {
  let deck = try cards(
    "> Two people see it.\n>\n> — Mara\n\n---\nWorth it,<br>if you\ndo it.  \nTry `<b>`\\\n<b>now</b>!"
  )
  #expect(
    deck.map(\.text) == ["Two people see it.\n— Mara", "Worth it,\nif you do it.\nTry <b>\nnow!"])
}

@Test func theEndOfAnHTMLBlockBeginsANewLine() throws {
  let card = try cards("<details><summary>More</summary>In the <i>wiki</i>.</details>").first
  #expect(card?.text == "More\nIn the wiki.")
}

@Test func usualFactsAboutTheDocumentAreNoFault() throws {
  #expect(try cards("---\ntitle: My talk\nauthor: Ada\ndate: 2026-12-23\n---\n# A").count == 1)
}

@Test func allFaultySlidesAreNamedAtOnce() throws {
  let long = (1...9).map { "- point \($0)" }.joined(separator: "\n")
  let message = fault("# Good\n# Many\n\(long)\n# Two\n- a\n```\nb\n```")
  #expect(message.contains("In slide 2 (Many): ") && message.contains("not 9"), "\(message)")
  #expect(fault("# " + String(repeating: "x", count: 200)).count < 160)
  #expect(message.contains("\nIn slide 3 (Two): "), "\(message)")
}

@Test func aPictureFromTheWebAndNotesWithoutASlideAreExplained() {
  #expect(fault("# A\n![](https://example.com/a.png)").contains("Save"))
  #expect(fault("<!-- only notes -->\n# B").contains("In slide 1: "))
}
