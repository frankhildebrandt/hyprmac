import Foundation
import HyprAvatarControl
import HyprIPC
import Testing

private func flow(_ lines: String...) throws -> Card.Flow {
  let json = try Wire.encode(["card": ["flow": lines.joined(separator: "\n")]])
  let patch = try DisplayPatch(json)
  return try #require(try patch.applied(to: nil, sources: [], side: .right).card?.flow)
}

/// The links in short form, such as a>b and a>b:text.
private func links(_ flow: Card.Flow) -> [String] {
  flow.links.map { "\($0.from)>\($0.to)" + ($0.text.map { ":" + $0 } ?? "") }
}

@Test func aMermaidFlowchartBecomesBoxesAndLinks() throws {
  let flow = try flow(
    "flowchart LR", "  shop([Webshop]) --> api[\"The API\"]", "  api -->|ask| paid{Paid?}",
    "  paid -- yes --> db[(Orders)]", "  paid -.->|no| mail")
  #expect(flow.nodes.map(\.id) == ["shop", "api", "paid", "db", "mail"])
  #expect(flow.nodes.map(\.text) == ["Webshop", "The API", "Paid?", "Orders", "mail"])
  #expect(flow.nodes.map(\.shape) == [.round, nil, .decision, .store, nil])
  #expect(links(flow) == ["shop>api", "api>paid:ask", "paid>db:yes", "paid>mail:no"])
}

@Test(arguments: [
  ("a --> b --> c", ["a>b", "b>c"]), ("a & b --> c & d", ["a>c", "a>d", "b>c", "b>d"]),
  ("a-->b;b-->c", ["a>b", "b>c"]), ("a ---- b", ["a>b"]), ("a <--> b", ["a>b"]),
  ("a == hot way ==> b", ["a>b:hot way"]), ("a -. maybe .-> b", ["a>b:maybe"]),
  ("a --x b\nb --o c", ["a>b", "b>c"]), ("a---|text|b", ["a>b:text"]),
  ("a:::hot-->b", ["a>b"]), ("a:::very-hot --> b", ["a>b"]),
  ("my-node --> other_1", ["my-node>other_1"]), ("a -->|\"x --> y\"| b", ["a>b:x --> y"]),
])
func everyKindOfMermaidLinkIsRead(_ line: String, _ expected: [String]) throws {
  #expect(try links(flow("graph TD", line)) == expected)
}

@Test func aBoxKeepsTheTextOfItsFirstDescription() throws {
  let flow = try flow("graph TD;", "a --> b", "b(Later<br/>named)", "a[First] --> c((Round))")
  #expect(flow.nodes.map(\.text) == ["First", "Later named", "Round"])
  #expect(flow.nodes.map(\.shape) == [nil, nil, .round])
}

@Test func aFrameWithSlantedSidesKeepsItsWholeText() throws {
  let flow = try flow("graph TD", "a[/Input/] --> b[\\Output\\]", "b --> c[/api/users]")
  #expect(flow.nodes.map(\.text) == ["Input", "Output", "/api/users"])
}

@Test func aLinkToAGroupShowsTheNameOfTheGroup() throws {
  let flow = try flow(
    "flowchart LR", "subgraph be[Back end]", "api --> db", "end", "subgraph fe", "web", "end",
    "web --> be")
  #expect(flow.nodes.map(\.text) == ["api", "db", "web", "Back end"])
}

/// Commands are read on the main thread, so no text may take long.
@Test(.timeLimit(.minutes(1))) func manyBlanksAreReadAtOnce() throws {
  let start = ContinuousClock.now
  _ = try? flow("graph TD", "a --" + String(repeating: " ", count: 4000) + "x")
  #expect(ContinuousClock.now - start < .seconds(1))
}

@Test func theLookOfAMermaidFlowchartDoesNotMatter() throws {
  let flow = try flow(
    "%%{init: {'theme':'dark'}}%%", "flowchart TB", "%% a comment", "subgraph one [Group]",
    "direction LR", "a:::hot --> b", "end", "classDef hot fill:#f00", "class b hot",
    "style a fill:#f9f", "linkStyle 0 stroke:#fff", "click a \"https://example.com\"")
  #expect(links(flow) == ["a>b"] && flow.nodes.count == 2)
}

@Test(arguments: [
  ("sequenceDiagram\nA->>B: Hi", "flowchart"), ("flowchart LR\na[Open --> b", "line 2"),
  ("flowchart LR", "nodes"), ("flowchart LR\na --> ", "line 2"),
])
func aFaultyMermaidTextNamesItsFault(_ text: String, _ reason: String) {
  let error = #expect(throws: CommandError.self) { try flow(text) }
  #expect(error?.message.contains(reason) == true, "\(error?.message ?? "")")
}

private func slide(_ markdown: String) throws -> Card? {
  try DeckPlan(TalkFile.expanded(#"{"file":"/talks/year.md"}"#) { _ in markdown })
    .deck(pages: [], side: .right) { $0 }.slides.first?.display.card
}

@Test func aFlowchartInAMarkdownTalkIsDrawn() throws {
  let card = try slide("# Plan\n\nHow it goes\n\n```mermaid\nflowchart LR\n  a --> b\n```")
  #expect(card?.flow?.nodes.count == 2 && card?.lead == "How it goes" && card?.code == nil)
}

@Test func anotherMermaidDiagramStaysSourceCode() throws {
  #expect(try slide("```mermaid\nsequenceDiagram\n  A->>B: Hi\n```")?.code != nil)
}
