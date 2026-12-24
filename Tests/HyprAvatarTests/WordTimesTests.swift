import Foundation
import HyprAvatarControl
import Testing

@testable import HyprAvatarApp

private func heard(_ list: (String, Double, Double)...) -> [HeardWord] {
  list.map { HeardWord(text: $0.0, span: Span(start: $0.1, end: $0.2)) }
}

/// Seconds without the error of binary fractions.
private func round(_ list: [Double]) -> [Double] { list.map { ($0 * 1000).rounded() / 1000 } }

@Test func everyWrittenWordGetsTheTimeAtWhichItWasHeard() throws {
  let words = try #require(
    WordTimes.of(
      "Guten Morgen, Frank!",
      heard: heard(("guten", 0, 0.5), ("Morgen", 0.5, 1), ("Frank.", 1, 1.5)), pauses: []))
  #expect(round(words.map(\.start)) == [0, 0.5, 1] && round(words.map(\.end)) == [0.5, 1, 1.5])
}

@Test func wordsHeardDifferentlyShareTheTimeBetweenTheirNeighbours() throws {
  let words = try #require(
    WordTimes.of(
      "Das sind 59 Pull Requests von uns.",
      heard: heard(
        ("Das", 0, 0.3), ("sind", 0.3, 0.6), ("neunundfünfzig", 0.6, 1.6),
        ("Pulrequests", 1.6, 2.6),
        ("von", 2.6, 2.8), ("uns", 2.8, 3.2)), pauses: []))
  #expect(words.count == 7)
  #expect(round([words[2].start, words[4].end, words[5].start]) == [0.6, 2.6, 2.6])
  #expect(zip(words, words.dropFirst()).allSatisfy { $0.end <= $1.start + 1e-9 })
  #expect(words[2...4].allSatisfy { $0.end > $0.start })
}

@Test func aPauseBelongsToNoWord() throws {
  let words = try #require(
    WordTimes.of(
      "Schau mal, was passiert.",
      heard: heard(("Schau", 0, 0.4), ("mal,", 0.4, 0.9), ("was", 0.9, 1.2), ("passiert.", 1.2, 2)),
      pauses: [Span(start: 0, end: 0.1), Span(start: 0.6, end: 0.8), Span(start: 1.8, end: 2)]))
  #expect(
    round(words.map(\.start)) == [0.1, 0.4, 0.8, 1.2]
      && round(words.map(\.end)) == [0.4, 0.6, 1.2, 1.8])
}

@Test func aTextThatWasHardlyUnderstoodHasNoTimes() {
  let wrong = heard(("ganz", 0, 1), ("anders", 1, 2))
  #expect(WordTimes.of("Guten Morgen, Frank!", heard: wrong, pauses: []) == nil)
  #expect(WordTimes.of("Guten Morgen, Frank!", heard: [], pauses: []) == nil)
}

@Test func aRecordingKnowsItsPauses() {
  let tone = (0..<500).map { Int16(8000 * sin(Double($0))) }
  let silence = [Int16](repeating: 0, count: 300)
  let click = [Int16](repeating: 0, count: 60)
  let samples = (silence + tone + click + tone + silence).withUnsafeBytes { Data($0) }
  let pauses = Recording(samples: samples, rate: 1000).pauses
  #expect(round(pauses.map(\.start)) == [0, 1.36] && round(pauses.map(\.end)) == [0.3, 1.66])
  #expect(Recording.silence(1).pauses.isEmpty)
}

@Test func thePhrasesTakeTheTimesOfTheirWords() {
  let words = [Span(start: 0.1, end: 0.4), Span(start: 0.5, end: 0.9)]
  let speech = Speech(
    "Hallo! Guten Tag.", after: nil, lengths: ["Hallo!": 0.8, "Guten Tag.": 1],
    words: ["Guten Tag.": words])
  #expect(speech.phrases[0].words == nil)
  #expect(speech.phrases[1].words?.map(\.start) == [1.35, 1.75])
  #expect(speech.seconds == 2.25)
}

@Test func aLongSentenceBreaksWhereItsWordsDo() throws {
  let long = Array(repeating: "Wort", count: 40).joined(separator: " ") + "."
  let words = (0..<40).map { Span(start: Double($0), end: Double($0) + 0.8) }
  let phrases = Speech(
    long, after: nil, lengths: [Line(stringLiteral: long): 41],
    words: [Line(stringLiteral: long): words]
  ).phrases
  #expect(phrases.count > 1 && round([phrases.last?.end ?? 0]) == [41])
  for phrase in phrases {
    let count = phrase.text.split(separator: " ").count
    #expect(phrase.words?.count == count && phrase.words?.first?.start == phrase.start)
  }
}
