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

private func slide(_ message: String) throws -> Card? {
  let talk = try TalkFile.expanded(#"{"file":"/talks/a.md"}"#) { _ in
    "# Sign-in\n\n```mermaid\nsequenceDiagram\n  \(message)\n```"
  }
  return try DeckPlan(talk).deck(pages: [], side: .right) { $0 }.slides.first?.display?.card
}

@Test func aSequenceDiagramInAMarkdownTalkIsDrawn() throws {
  let card = try slide("A->>B: Hi")
  #expect(card?.sequence?.messages.count == 1 && card?.code == nil)
}

/// Such a talk opened before the stage could draw sequence diagrams.
@Test(arguments: ["A->>B:", "A->>A: Alone", "participant A@{ \"type\": \"queue\" }"])
func aSequenceDiagramWithoutRoomOnACardStaysSourceCode(_ message: String) throws {
  let card = try slide(message)
  #expect(card?.sequence == nil && card?.code?.contains(message) == true)
}

@Test func anActorMayBeCalledLikeAGroup() throws {
  let sequence = try mermaid(
    "sequenceDiagram", "Box ->> App: Hi", "Link ->> App: Open", "loop Box", "end", "App -->> Box: x"
  )
  #expect(short(sequence) == ["Box>App:Hi", "Link>App:Open", "App~Box:x"])
}

/// The page compares names letter by letter, so both spellings of an umlaut become the same.
@Test func namesWithUmlautsMatchInEverySpelling() throws {
  let (composed, separate) = ("Pr\u{FC}fung", "Pru\u{308}fung")
  let sequence = try #require(
    card(
      #"{"sequence":{"actors":["\#(composed)","b"],"messages":[{"from":"\#(separate)","to":"b","text":"x"}]}}"#
    ).sequence)
  #expect(sequence.messages[0].from.utf8.elementsEqual(composed.utf8))
  let board = try #require(
    card(
      #"{"board":{"lanes":["\#(composed)","b"],"entries":[{"text":"x","lane":"\#(separate)"}]}}"#
    ).board)
  #expect(board.entries[0].lane.utf8.elementsEqual(composed.utf8))
  let flow = try #require(
    card(
      #"{"flow":{"nodes":["\#(composed)","b"],"links":[{"from":"\#(separate)","to":"b"},{"from":"b","to":"\#(separate)"}]}}"#
    ).flow)
  #expect(flow.links[0].from.utf8.elementsEqual(composed.utf8))
  #expect(flow.links[1].to.utf8.elementsEqual(composed.utf8))
}
