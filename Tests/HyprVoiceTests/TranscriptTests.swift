import Foundation
import HyprVoice
import Testing

@Test func aShortTranscriptGrowsToThreeRowsThenMovesOldWordsIntoTheFade() {
  let short = TranscriptLines("Nur ein Satz.", width: 424)
  #expect(short.rows.map(\.text) == ["Nur ein Satz."])
  #expect(!short.overflows)
  let full = TranscriptLines("Eins\nZwei\nDrei", width: 424)
  #expect(!full.overflows)
  #expect(short.height < full.height)
  let scrolling = TranscriptLines("Eins\nZwei\nDrei\nVier\nFünf", width: 424)
  #expect(scrolling.height == full.height)
  #expect(scrolling.height == OverlayPlacement.transcriptSize.height)
  #expect(scrolling.overflows)
  #expect(scrolling.rows.map(\.text) == ["Zwei", "Drei", "Vier", "Fünf"])
  #expect(scrolling.rows[0].id == full.rows[1].id)
  #expect(scrolling.rows.map(\.y) == [-9, 15, 39, 63])
}

@Test func aNarrowerPaneWrapsAtWordsAndPreservesUnicode() {
  let words = "Öffne heute das neue Fenster im Chat 👩🏽‍💻"
  let wide = TranscriptLines(words, width: 424)
  let narrow = TranscriptLines(words, width: 264)
  #expect(wide.rows.count == 1)
  #expect(narrow.rows.count == 2)
  #expect(narrow.rows.map(\.text).joined(separator: " ") == words)
  let run = String(repeating: "界", count: 400) + "👨‍👩‍👧‍👦"
  let last = TranscriptLines(run, width: 264)
  #expect(last.rows.count == 4)
  #expect(last.rows.last?.text.last == "👨‍👩‍👧‍👦")
  #expect(!last.rows.contains { $0.text.contains("\u{fffd}") })
}

@Test func theTypewriterShowsOnlyNewCharactersAndNeverSplitsAGrapheme() {
  let start = "Heute "
  let steps = TranscriptLines.steps(from: start, to: start + "👨‍👧‍👦ü!", reduced: false)
  #expect(steps == ["Heute 👨‍👧‍👦", "Heute 👨‍👧‍👦ü", "Heute 👨‍👧‍👦ü!"])
  let large = String(repeating: "Wort ", count: 800)
  let jump = TranscriptLines.steps(from: "", to: large, reduced: false)
  #expect(jump.count <= 10)
  #expect(jump.last == large[...])
}

@Test func correctionsAndReducedMotionSkipTheTypewriter() {
  let final = "Morgen am Bahnhof."
  #expect(TranscriptLines.steps(from: "Heute am", to: final, reduced: false) == [final[...]])
  #expect(TranscriptLines.steps(from: "Morgen", to: final, reduced: true) == [final[...]])
  #expect(TranscriptLines.steps(from: "Morgen", to: "", reduced: false) == [""])
}
