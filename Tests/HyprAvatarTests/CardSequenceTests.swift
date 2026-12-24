import HyprAvatarControl
import HyprIPC
import Testing

private func card(_ json: String) throws -> Card {
  let patch = try DisplayPatch(#"{"card":\#(json)}"#)
  return try #require(try patch.applied(to: nil, sources: [], side: .right).card)
}

private func mermaid(_ lines: String...) throws -> Card.Sequence {
  let text = lines.joined(separator: "\n")
  return try #require(try card(Wire.encode(["sequence": text])).sequence)
}

/// The messages in short form, such as a>b:text and a<b:text for a reply to a.
private func short(_ sequence: Card.Sequence) -> [String] {
  sequence.messages.map { "\($0.from)\($0.reply ? "~" : ">")\($0.to):\($0.text)" }
}

@Test func everyMessageIsAnEntry() throws {
  let card = try card(
    #"{"sequence":{"actors":["App","API"],"messages":[{"from":"App","to":"API","text":"Ask"},{"from":"API","to":"App","text":"Answer","reply":true}]}}"#
  )
  #expect(card.entries == 2)
  #expect(card.sequence.map(short) == ["App>API:Ask", "API~App:Answer"])
}

@Test func aSequenceStaysTheSameWhileItsRatingsChange() throws {
  func source(_ rest: String) throws -> String {
    try card(
      #"{"sequence":{"actors":["a","b"],"messages":[{"from":"a","to":"b","text":"x"\#(rest)}]}}"#
    ).source
  }
  #expect(try source("") == source(#","rating":"bad""#))
  #expect(try source("") != source(#","reply":true"#))
}

@Test func aSequenceDiagramOfMermaidIsRead() throws {
  let sequence = try mermaid(
    "sequenceDiagram", "  autonumber", "  actor U as You", "  participant A as The <b>app</b>",
    "  U->>+A: Open", "  Note over U,A: ignored", "  loop Every minute", "  A->>API: Ask; again",
    "  end", "  API-->>A: Token", "  A->>A: Check", "  A--x-U: Refused")
  #expect(sequence.actors == ["You", "The app", "API"])
  #expect(
    short(sequence) == [
      "You>The app:Open", "The app>API:Ask; again", "API~The app:Token", "The app>The app:Check",
      "The app~You:Refused",
    ])
}

@Test(arguments: [
  (#"{"sequence":{"actors":["a"],"messages":[]}}"#, "actors as a list of 2 to 6"),
  (#"{"sequence":{"actors":["a","a"],"messages":[{"from":"a","to":"a","text":"x"}]}}"#, "two"),
  (#"{"sequence":{"actors":["a","b"],"messages":[{"from":"a","to":"c","text":"x"}]}}"#, "a, b"),
  (#"{"sequence":"sequenceDiagram\nparticipant A\nA=>B: x"}"#, "line 3"),
  (#"{"sequence":"flowchart LR\na --> b"}"#, "sequenceDiagram"),
])
func aFaultySequenceNamesItsFault(_ json: String, _ reason: String) {
  let error = #expect(throws: CommandError.self) { try card(json) }
  #expect(error?.message.contains(reason) == true, "\(error?.message ?? "")")
}

@Test func aSequenceDiagramInAMarkdownTalkIsDrawn() throws {
  let talk = try TalkFile.expanded(#"{"file":"/talks/a.md"}"#) { _ in
    "# Sign-in\n\n```mermaid\nsequenceDiagram\n  A->>B: Hi\n```"
  }
  let card = try DeckPlan(talk).deck(pages: [], side: .right) { $0 }.slides.first?.display.card
  #expect(card?.sequence?.messages.count == 1 && card?.code == nil)
}
