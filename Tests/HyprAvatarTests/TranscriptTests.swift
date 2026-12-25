import HyprAvatarControl
import HyprIPC
import Testing

/// One word per half second.
func transcript(_ text: String, seconds: Double? = nil) -> Transcript {
  let words = text.split(separator: " ").enumerated().map {
    Transcript.Word(String($1), from: Double($0) / 2, to: Double($0) / 2 + 0.4)
  }
  return Transcript(
    language: "de-DE", seconds: seconds ?? Double(words.count) / 2, words: words)
}

private let speech = transcript(
  "Liebe Kollegen, das war ein Jahr. Das Projekt läuft. Das Projekt ITSM läuft weiter.")

private func deck(_ slides: String, _ more: String = "") throws -> Deck {
  try DeckPlan(#"{"take":"speaker","slides":[\#(slides)]\#(more)}"#)
    .deck(pages: [], side: .right, transcript: speech) { $0 }
}

private func message(_ slides: String) -> String? {
  #expect(throws: CommandError.self) { try deck(slides) }?.message
}

private let title = #"{"card":{"title":"a"}}"#
private func slide(at place: String) -> String { #"{"card":{"title":"b"},"at":\#(place)}"# }

@Test func aTranscriptIsReadInSentences() {
  #expect(speech.sentences.map(\.count) == [6, 3, 5])
}

@Test func slidesFollowTheWordsOfTheRecording() throws {
  var deck = try deck(
    [title, slide(at: #""das projekt""#), slide(at: "5.5")].joined(separator: ","))
  #expect(deck.isPlaying && deck.take == "speaker" && deck.position == 0)
  #expect(abs(deck.duration() - 2.7) < 1e-9)
  try deck.go("next")
  #expect(abs(deck.position - 2.7) < 1e-9)
  try deck.go("next")
  #expect(abs(deck.position - 5.5) < 1e-9)
  #expect(abs(deck.length() - 7) < 1e-9)
}

@Test func theSameWordsAreFoundAgainAfterTheSlideBefore() throws {
  let twice = [title, slide(at: #""Das Projekt""#), slide(at: #""das Projekt""#)]
  var deck = try deck(twice.joined(separator: ","))
  try deck.go("last")
  #expect(abs(deck.position - 4.2) < 1e-9)
}

@Test func everyRevealedEntryHasItsOwnWords() throws {
  let list = #"{"card":{"title":"b","items":["x","y"]},"shown":1,"at":["Das Projekt","ITSM"]}"#
  var deck = try deck(title + "," + list)
  try deck.go("next")
  try deck.go("next")
  #expect(deck.slide.display?.card?.title == "b" && abs(deck.position - 5.2) < 1e-9)
}

@Test func unknownWordsAndMissingPlacesNameTheirSlide() {
  #expect(
    message([title, slide(at: #""Feierabend""#)].joined(separator: ","))?
      .contains("In slide 2 (b): “Feierabend”") == true)
  #expect(message([title, title].joined(separator: ","))?.contains("Expected at") == true)
  #expect(
    message([title, slide(at: "5"), slide(at: "5.1")].joined(separator: ","))?
      .contains("In slide 3") == true)
  #expect(message([title, slide(at: "90")].joined(separator: ",")) != nil)
}

@Test(arguments: [
  #"{"slides":[{"card":{"title":"a"}},{"card":{"title":"b"},"at":"das"}]}"#,
  #"{"take":"speaker","slides":[{"card":{"title":"a"},"say":"Hallo."}]}"#,
  #"{"take":"speaker","slides":[{"card":{"title":"a"},"seconds":4}]}"#,
  #"{"take":"speaker","slides":[{"card":{"title":"a"},"at":"das"}]}"#,
  #"{"take":"speaker","slides":[{"card":{"title":"a"}},{"card":{"title":"b"},"at":{}}]}"#,
  #"{"take":"speaker","file":"/tmp/talk.pdf"}"#,
])
func aTalkWithARecordingRefusesOtherTimes(_ json: String) {
  #expect(throws: CommandError.self) { try DeckPlan(json) }
}
