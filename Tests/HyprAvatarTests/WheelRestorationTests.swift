import Foundation
import HyprAvatarControl
import HyprIPC
import Testing

@testable import HyprAvatarApp

private let draw = ["avatar.prop.call", "lunch", "draw", "{}"]
private let turning = #"""
  {"card":{"title":"First"},"commands":[["avatar.prop.call","lunch","spin",{"field":3}]]}
  """#
private let still = #"{"card":{"title":"Still"}}"#

private func talk(_ slides: String..., loop: Bool = false) throws -> Deck {
  try DeckPlan(#"{"loop":\#(loop),"slides":[\#(slides.joined(separator: ","))]}"#)
    .deck(pages: [], side: .right) { $0 }
}

@MainActor @Test(arguments: ["close", "begin", "previous"])
func restoringAnOlderWinnerDoesNotPlayTheDrawAgain(_ action: String) throws {
  var show = try WheelShow()
  let clock = FilmClock()
  _ = try show.stage.keep(draw, lights: show.lights, addons: show.addons, now: clock.now) { _ in 5 }
  clock.set("ready", after: 4) {}
  try #require(clock.step())
  let director = try show.director(clock)
  _ = try director.begin(talk(still, turning))
  _ = try director.go("next")
  let last = try #require(director.state.props.first?.calls["spin"])
  #expect(last.serial == 2 && last.values["field"] == .number(3))
  switch action {
  case "close": director.close()
  case "begin": _ = try director.begin(talk(still))
  default: _ = try director.go("previous")
  }
  let restored = try #require(director.state.props.first?.calls["spin"])
  #expect(restored.serial == 0 && restored.values["field"] == .number(5))
  #expect(restored.previous == restored.values)
  var stage = director.state
  _ = try stage.keep(draw, lights: show.lights, addons: show.addons, now: clock.now) { _ in 4 }
  #expect(try #require(stage.props.first?.calls["spin"]).serial > last.serial)
}

@MainActor @Test(arguments: ["previous", "next"])
func revisitingASlidePlaysItsSpinAgain(_ direction: String) throws {
  let clock = FilmClock()
  let director = try WheelShow().director(clock)
  let deck = try talk(turning, still, loop: true)
  _ = director.begin(deck)
  let first = try #require(director.state.props.first?.calls["spin"])
  clock.set("ready", after: 4) {}
  try #require(clock.step())
  _ = try director.go("next")
  #expect(try director.go(direction)["problems"] == nil)
  let again = try #require(director.state.props.first?.calls["spin"])
  #expect(again.serial > first.serial && first.serial > 0)
  #expect(again.values == first.values && again.previous == first.previous)
}

@MainActor @Test func aLiveDrawOnAnUnchangedListKeepsPlayingWhenTheTalkEnds() throws {
  let clock = FilmClock()
  let show = try WheelShow()
  let director = try show.director(clock)
  _ = try director.begin(talk(turning))
  clock.set("ready", after: 4) {}
  try #require(clock.step())
  var stage = director.state
  _ = try stage.keep(draw, lights: show.lights, addons: show.addons, now: clock.now) { _ in 5 }
  let visible = try #require(stage.props.first?.calls["spin"])
  stage.close(show.addons)
  #expect(stage.props.first?.calls["spin"] == visible)
  #expect(throws: CommandError.self) {
    try stage.keep(draw, lights: show.lights, addons: show.addons, now: clock.now)
  }
}
