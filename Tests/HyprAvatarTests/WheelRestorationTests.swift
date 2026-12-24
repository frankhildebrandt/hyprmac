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

@MainActor @Test(arguments: [1.0, 5.5])
func aSkippedSpinShowsItsResultAndLeavesTheWheelIdle(_ seconds: Double) throws {
  let clock = FilmClock()
  let show = try WheelShow()
  let director = try show.director(clock)
  let skipped = turning.replacingOccurrences(of: #""card""#, with: #""seconds":\#(seconds),"card""#)
  _ = try director.begin(talk(still, skipped, still))
  #expect(try director.go("3")["problems"] == nil)
  var stage = director.state
  let spin = try #require(stage.props.first?.calls["spin"])
  #expect(spin.serial == 0 && spin.previous == spin.values)
  #expect(spin.values["field"] == .number(3))
  let fill = ["avatar.prop.call", "lunch", "fill", #"{"entries":"A\nB"}"#]
  _ = try stage.keep(fill, lights: show.lights, addons: show.addons, now: clock.now)
  #expect(stage.props.first?.calls["spin"]?.values["field"] == .number(1))
}

@MainActor @Test func rehearsalAlsoSettlesAPastSpinAfterTheFirstVisibleSlide() throws {
  let deck = try talk(
    #"{"card":{"title":"First"},"seconds":1,"commands":[["avatar.prop.call","lunch","spin",{"field":3}]]}"#,
    #"{"card":{"title":"Still"},"seconds":1}"#,
    #"{"card":{"title":"Next"},"commands":[["avatar.prop.call","lunch","spin",{"field":4}]]}"#
  ).film(from: 2)
  let clock = FilmClock()
  let director = try WheelShow().director(clock)
  #expect(director.begin(deck)["problems"] == nil)
  #expect(director.state.props.first?.calls["spin"]?.serial == 0)
  try #require(clock.step())
  let spin = try #require(director.state.props.first?.calls["spin"])
  #expect(spin.serial > 0 && spin.values["field"] == .number(4))
}

@MainActor @Test func statusRetainsOnlyTenDistinctAutoplayProblems() throws {
  let show = try WheelShow()
  let clock = FilmClock()
  let director = try show.director(clock)
  let slides = Array(repeating: turning, count: 13).joined(separator: ",")
  let deck = try talk(still, slides, loop: true)
  _ = director.begin(deck)
  var stage = director.state
  _ = try stage.keep(draw, lights: show.lights, addons: show.addons, now: clock.now) { _ in 5 }
  director.show(stage)
  for _ in 0..<13 { director.playOn() }
  let issues = director.playbackProblems
  #expect(issues.count == 10 && Set(issues).count == 10)
  #expect(issues.first?.hasPrefix("In slide 5:") == true)
  #expect(issues.last?.hasPrefix("In slide 14:") == true)
}

@MainActor @Test(arguments: ["previous", "loop", "begin", "replace"])
func aRecreatedWheelPlaysANewSpinEvenIfThePageKeepsItsClock(_ action: String) throws {
  let clock = FilmClock()
  var show = try WheelShow()
  try show.stage.apply(["avatar.prop.remove", "lunch"], lights: show.lights, addons: show.addons)
  let director = try show.director(clock)
  let place = #"["avatar.prop.set",{"id":"lunch","addon":"lucky-wheel"}]"#
  let spin = #"["avatar.prop.call","lunch","spin",{"field":3}]"#
  let placed = #"{"card":{"title":"Wheel"},"commands":[\#(place)]}"#
  let both = #"{"card":{"title":"Spin"},"commands":[\#(place),\#(spin)]}"#
  let replace = #"""
    {"card":{"title":"New"},"commands":[["avatar.prop.remove","lunch"],\#(place),\#(spin)]}
    """#
  switch action {
  case "loop": _ = try director.begin(talk(both, still, loop: true))
  case "replace": _ = try director.begin(talk(both, still, replace))
  default:
    _ = try director.begin(talk(placed, turning, still))
    _ = try director.go("next")
  }
  let first = try #require(director.state.props.first?.calls["spin"])
  #expect(first.serial == 1)
  _ = try director.go("next")
  #expect(director.state.props.first?.calls["spin"] == first)
  clock.set("ready", after: 4) {}
  try #require(clock.step())
  switch action {
  case "begin": _ = try director.begin(talk(both))
  case "previous": _ = try director.go("previous")
  default: _ = try director.go("next")
  }
  let second = try #require(director.state.props.first?.calls["spin"])
  #expect(second.serial > first.serial && second.values == first.values)
}

@MainActor @Test func aRecreatedWheelDoesNotPlayASkippedSpinThatLooksLikeThePreviousOne() throws {
  let clock = FilmClock()
  var show = try WheelShow()
  try show.stage.apply(["avatar.prop.remove", "lunch"], lights: show.lights, addons: show.addons)
  let director = try show.director(clock)
  let both = #"""
    {"card":{"title":"First"},"seconds":1,"commands":[
      ["avatar.prop.set",{"id":"lunch","addon":"lucky-wheel"}],
      ["avatar.prop.call","lunch","spin",{"field":3}]
    ]}
    """#
  _ = try director.begin(talk(both, still, still))
  _ = try director.go("last")
  _ = try director.go("previous")
  let result = try #require(director.state.props.first?.calls["spin"])
  #expect(result.serial == 0 && result.values["field"] == .number(3))
  var stage = director.state
  _ = try stage.keep(draw, lights: show.lights, addons: show.addons, now: clock.now)
}
