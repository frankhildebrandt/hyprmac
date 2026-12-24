import Foundation
import HyprAvatarControl
import HyprIPC
import Testing

@testable import HyprAvatarApp

/// The slides of a Markdown file as the display would show them.
private func slides(_ markdown: String) throws -> [Deck.Slide] {
  try DeckPlan(TalkFile.expanded(#"{"file":"/talks/year.md"}"#) { _ in markdown })
    .deck(pages: [], side: .right) { $0 }.slides
}

@Test func headingsAndRulesBeginNewSlides() throws {
  let deck = try slides(
    """
    # Our year

    Welcome to a **short** look back at [2026](https://example.com).

    ## Three goals

    - Measure
    - Understand
    - Act

    ---

    > The best talk is the one you do not notice.
    """)
  #expect(deck.map(\.display?.card?.title) == ["Our year", "Three goals", nil])
  #expect(deck[0].display?.card?.text == "Welcome to a short look back at 2026.")
  #expect(deck[1].display?.card?.items == ["Measure", "Understand", "Act"])
  #expect(deck[1].display?.card?.bullets == true)
  #expect(deck[1].display?.shown == nil)
  #expect(deck[2].display?.card?.text == "The best talk is the one you do not notice.")
}

@Test func starsRevealTheirPointsOneByOneAndTasksBecomeSteps() throws {
  let deck = try slides("# A\n* one\n* two\n# B\n- [x] Build\n- [ ] Ship\n# C\n1. first\n2. second")
  #expect(deck[0].display?.shown == 1 && deck[0].display?.card?.items == ["one", "two"])
  #expect(deck[1].display?.card?.steps?.map(\.state) == [.done, .open])
  #expect(deck[2].display?.card?.items == ["first", "second"] && deck[2].display?.shown == nil)
  #expect(deck[2].display?.card?.bullets == nil)
}

@Test func tablesAndSourceCodeKeepTheirShape() throws {
  let deck = try slides(
    """
    # Numbers
    | Team | 2026 |
    | :--- | ---: |
    | North | `5.6` |
    | South \\| West | 2.9 |

    # Code
    ```swift
    # no heading
    let a = 1

    ---
    ```
    """)
  #expect(deck.count == 2)
  #expect(deck[0].display?.card?.table?.columns == ["Team", "2026"])
  #expect(deck[0].display?.card?.table?.rows == [["North", "5.6"], ["South | West", "2.9"]])
  #expect(deck[1].display?.card?.code == "# no heading\nlet a = 1\n\n---")
}

@Test func aPictureFillsTheSlideOrStandsBesideTheText() throws {
  let deck = try slides(
    "![](img/map%20one.png)\n\n---\n# Map\n![A map](/maps/two.png)\n\n---\n![](clip.mov)")
  #expect(deck.map(\.display?.source).first == "/talks/img/map one.png")
  #expect(deck[1].display?.card?.picture == "/maps/two.png")
  #expect(deck[2].display?.source == "/talks/clip.mov")
}

@Test func commentsHoldNotesAndWordsAndABlockAddsEverythingElse() throws {
  let deck = try slides(
    """
    # Hello
    <!-- Greet
    everyone. -->
    <!-- say: Welcome to my talk! -->
    ```slide
    { "gesture": "wave", "card": { "label": "2026" }, "commands": [["avatar.light", "stage"]] }
    ```
    """)
  let slide = try #require(deck.first)
  #expect(slide.notes == "Greet\neveryone." && slide.say == "Welcome to my talk!")
  #expect(slide.gesture == .wave && slide.commands == [["avatar.light", "stage"]])
  #expect(slide.display?.card?.title == "Hello" && slide.display?.card?.label == "2026")
}

@Test func theHeadOfTheFileSetsTheTalkAndTheCommandWins() throws {
  let markdown = "---\ntransition: wipe\nsize: normal\nautoplay: true\nseconds: 7\n---\n# A\n# B"
  let expanded = try TalkFile.expanded(#"{"file":"/a.md","size":"large"}"#) { _ in markdown }
  let deck = try DeckPlan(expanded).deck(pages: [], side: .right) { $0 }
  #expect(deck.isPlaying && deck.slides.count == 2)
  #expect(deck.slides[0].display?.transition == .wipe && deck.slides[0].display?.size == .large)
  #expect(deck.slides[0].seconds == 7)
}

@Test func aShowFileFindsItsPicturesBesideItself() throws {
  let show =
    #"{"autoplay":true,"slides":[{"file":"one.png"},{"card":{"title":"a","picture":"img/two.png"}}]}"#
  let json = try TalkFile.expanded(#"{"file":"/talks/show.json"}"#) { path in
    #expect(path == "/talks/show.json")
    return show
  }
  #expect(
    AvatarCommand.files(["avatar.deck.open", json]) == ["/talks/one.png", "/talks/img/two.png"])
}

@Test func otherDocumentsStayAsTheyAre() throws {
  for json in [#"{"file":"/a.pdf"}"#, #"{"slides":[{"card":{"title":"a"}}]}"#] {
    #expect(
      try TalkFile.expanded(json) { _ in
        Issue.record("nothing to read")
        return ""
      } == json)
  }
}

@Test(arguments: [
  ("", "no slides"), ("# A\n- one\n```\ncode\n```", "In slide 1"),
  ("# A\n# B\n![](https://example.com/a.png)", "In slide 2"),
  ("# A\n```slide\n{ oops }\n```", "In slide 1"), ("---\ncolour: red\n---\n# A", "colour"),
])
func aFaultyTalkNamesItsFault(_ markdown: String, _ reason: String) {
  let error = #expect(throws: CommandError.self) { try slides(markdown) }
  #expect(error?.message.contains(reason) == true, "\(error?.message ?? "")")
}

@MainActor @Test func aMarkdownFileOpensAsATalk() throws {
  let fixture = try RuntimeFixture()
  defer { fixture.close() }
  try fixture.runtime.start()
  let file = fixture.environment.root.appending(path: "talk.md")
  try Data("# One\n<!-- Start slowly -->\n# Two".utf8).write(to: file)
  let reply = try fixture.runtime.execute(["avatar.deck.open", #"{"file":"\#(file.path)"}"#])
  #expect(reply["of"] as? Int == 2 && reply["notes"] as? String == "Start slowly")
  #expect(throws: CommandError.self) {
    try fixture.runtime.execute(["avatar.deck.open", #"{"file":"/nowhere/talk.md"}"#])
  }
}

@Test(arguments: ["Infinity", "nan", "1e999"])
func aHeadWithoutAUsualNumberIsAnError(_ value: String) throws {
  let json = try TalkFile.expanded(#"{"file":"/talk.md"}"#) { _ in
    "---\nseconds: \(value)\n---\n# Hello"
  }
  #expect(throws: CommandError.self) { try DeckPlan(json) }
}

@Test func aNumberBeyondAllLimitsCannotBeSent() throws {
  let message = try Wire.decode(#"{"x":-1e310}"#)
  #expect(throws: CommandError.self) { try Wire.encode(message) }
}

@Test func aSlideOverridesTheProjectionAndTransitionIndependently() throws {
  let deck = try slides(
    """
    ---
    projection: scan
    transition: wipe
    ---
    # A
    ```slide
    {"projection":"line"}
    ```
    # B
    ```slide
    {"transition":"cut"}
    ```
    """)
  #expect(deck.map(\.display?.projection) == [.line, .scan])
  #expect(deck.map(\.display?.transition) == [.wipe, .cut])
}

@Test func theProjectionAppliesToEveryPageOfAPDF() throws {
  let deck = try DeckPlan(#"{"file":"/a.pdf","projection":"tiles","transition":"slide"}"#)
    .deck(pages: ["a", "b"], side: .right) { $0 }
  #expect(deck.slides.map(\.display?.projection) == [.tiles, .tiles])
  #expect(deck.slides.map(\.display?.transition) == [.slide, .slide])
}

@Test func aSyntaxErrorOfATalkNamesItsLine() {
  let show = #expect(throws: CommandError.self) {
    try TalkFile.expanded(#"{"file":"/talks/show.json"}"#) { _ in "{\n\"slides\": [\noops\n]}" }
  }
  #expect(show?.message.contains("/talks/show.json") == true)
  #expect(show?.message.contains("line 3") == true, "\(show?.message ?? "")")
  let block = #expect(throws: CommandError.self) {
    try slides("# A\n\n```slide\n{\n  oops\n}\n```")
  }
  #expect(block?.message.contains("line 2") == true, "\(block?.message ?? "")")
  #expect(block?.message.contains("count from its start") == true)
}

@MainActor @Test func aTalkThatCannotBeReadNamesTheReason() throws {
  let fixture = try RuntimeFixture()
  defer { fixture.close() }
  try fixture.runtime.start()
  let file = fixture.environment.root.appending(path: "talk.md")
  try Data([0x23, 0x20, 0xFF, 0xFE, 0xFF]).write(to: file)
  func reason(_ path: String) -> String {
    let error = #expect(throws: CommandError.self) {
      try fixture.runtime.execute(["avatar.deck.open", #"{"file":"\#(path)"}"#])
    }
    return error?.message.replacing(path, with: "") ?? ""
  }
  #expect(reason(file.path) != reason("/nowhere/talk.md"))
}
