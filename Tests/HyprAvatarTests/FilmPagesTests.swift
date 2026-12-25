import HyprAvatarControl
import Testing

@testable import HyprAvatarApp

@MainActor private func pages(_ slides: String, from start: Int = 1) throws -> [Display] {
  let deck = try DeckPlan(#"{"slides":[\#(slides)]}"#).deck(pages: [], side: .right) { $0 }
  let lights = LightTable()
  return FilmTalk(
    deck: try deck.film(from: start),
    stage: try StageState(light: "day", camera: .auto, lights: lights),
    voice: try spokenVoice(isSilent: true), lights: lights, addons: [:],
    recording: { _ in nil }
  ).pages.map(\.slide)
}

@MainActor @Test func everySlideIsOnePageWithAllItsEntries() throws {
  let pages = try pages(
    #"{"card":{"title":"a","items":["1","2","3"]},"shown":1},{"file":"/tmp/b.png"}"#)
  #expect(pages.count == 2 && pages[0].card?.title == "a" && pages[0].shown == nil)
  #expect(pages[1].source == "/tmp/b.png")
}

/// The talk may look at one detail after the other, but a reader sees the whole slide anyway.
@MainActor @Test func detailsOfASlideShareItsPage() throws {
  let card = #""card":{"title":"a","items":["1","2"]}"#
  let pages = try pages(
    #"{\#(card),"focus":1},{"focus":2},{"card":{"title":"b"}},{\#(card),"focus":1}"#)
  #expect(pages.map(\.card?.title) == ["a", "b", "a"])
  #expect(pages.allSatisfy { $0.focus == nil })
}

@MainActor @Test func newNumbersOnTheSameCardGetTheirOwnPage() throws {
  func card(_ value: Int) -> String {
    #"{"card":{"title":"a","chart":{"kind":"bars","values":[{"label":"x","value":\#(value)}]}}}"#
  }
  #expect(try pages([card(1), card(2)].joined(separator: ",")).count == 2)
}

@MainActor @Test func thePagesBeginAtTheRequestedSlide() throws {
  let slides = #"{"card":{"title":"a"}},{"card":{"title":"b"}}"#
  #expect(try pages(slides, from: 2).map(\.card?.title) == ["b"])
}

@MainActor @Test func slidesWithoutADisplayHaveNoPage() throws {
  let pages = try pages(
    #"{"gesture":"wave"},{"card":{"title":"a"}},{"blank":true},{"card":{"title":"b"}}"#)
  #expect(pages.map(\.card?.title) == ["a", "b"])
}
