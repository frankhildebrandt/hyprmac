import Foundation
import HyprAvatarControl
import HyprIPC
import Testing

@testable import HyprAvatarApp

private let spin = ["avatar.prop.call", "lunch", "spin"]
private let draw = ["avatar.prop.call", "lunch", "draw", "{}"]
private let fill = ["avatar.prop.call", "lunch", "fill"]

@Test func aDrawUsesTheStandardTurnsEvenWhenTheLastSpinHadNone() throws {
  var show = try WheelShow()
  let command = spin + [#"{"field":3,"turns":0}"#]
  try show.stage.apply(command, lights: show.lights, addons: show.addons)
  let result = try show.stage.keep(draw, lights: show.lights, addons: show.addons) { _ in 3 }
  #expect(result["field"] as? Int == 3)
  let call = try #require(show.stage.props.first?.calls["spin"])
  #expect(call.previous["turns"] == .number(0))
  #expect(call.values["turns"] == .number(5))
}

@Test(arguments: [draw, spin + [#"{"field":3}"#]])
func aLiveChoiceDoesNotPickASecondWinnerOnTheOriginalWheel(_ command: [String]) throws {
  var show = try WheelShow()
  let original = fill + [#"{"entries":"A\nB\nC"}"#]
  try show.stage.apply(original, lights: show.lights, addons: show.addons)
  try show.stage.apply(spin + [#"{"field":2}"#], lights: show.lights, addons: show.addons)
  let before = show.stage.props
  show.stage.open(show.addons)
  let meals = fill + [#"{"entries":"Pizza\nSushi\nBurger"}"#]
  try show.stage.apply(meals, lights: show.lights, addons: show.addons)
  var draws = 0
  let result = try show.stage.keep(command, lights: show.lights, addons: show.addons) { _ in
    draws += 1
    return 3
  }
  if command == draw {
    #expect(draws == 1 && result["text"] as? String == "Burger")
  } else {
    #expect(draws == 0)
  }
  #expect(show.stage.props.first?.calls["spin"]?.values["field"] == .number(3))
  show.stage.close(show.addons)
  #expect(show.stage.props.first?.calls["fill"] == before.first?.calls["fill"])
  #expect(show.stage.props.first?.calls["spin"]?.values == before.first?.calls["spin"]?.values)
}

@MainActor @Test func jumpingOverSlidesAppliesTheSameTimeLimitsAsPlayingThem() throws {
  let json = #"""
    {"slides":[
      {"card":{"title":"First"},"seconds":2,"commands":[["avatar.prop.call","lunch","spin",{"field":3}]]},
      {"card":{"title":"Second"},"seconds":2,"commands":[["avatar.prop.call","lunch","fill",{"entries":"A\nB"}]]},
      {"card":{"title":"Third"},"commands":[["avatar.prop.call","lunch","spin",{"field":6}]]}
    ]}
    """#
  var deck = try DeckPlan(json).deck(pages: [], side: .right) { $0 }
  try deck.go("last")
  let director = try WheelShow().director(FilmClock())
  let problems = try #require(director.begin(deck)["problems"] as? [String])
  #expect(problems.count == 1 && problems.first?.hasPrefix("In slide 2:") == true)
  let calls = try #require(director.state.props.first?.calls)
  #expect(calls["spin"]?.values["field"] == .number(6))
  #expect(calls["spin"]?.previous["field"] == .number(3))
  let second = try director.go("previous")
  #expect(second["problems"] as? [String] == problems)
  #expect(director.state.props.first?.calls["spin"]?.values["field"] == .number(3))
}

@MainActor @Test(arguments: [0.0, 3.999, 4.0, 5.0])
func aSkippedRefillRespectsTheVisibleSpinUntilItEnds(_ seconds: Double) throws {
  let json = #"""
    {"seconds":5,"slides":[
      {"card":{"title":"First"},"commands":[["avatar.prop.call","lunch","spin",{"field":3}]]},
      {"card":{"title":"Second"},"commands":[["avatar.prop.call","lunch","fill",{"entries":"A\nB"}]]},
      {"card":{"title":"Third"}}
    ]}
    """#
  let clock = FilmClock()
  let director = try WheelShow().director(clock)
  let deck = try DeckPlan(json).deck(pages: [], side: .right) { $0 }
  #expect(director.begin(deck)["problems"] == nil)
  let before = director.state.props.first?.calls
  clock.set("jump", after: seconds) {}
  try #require(clock.step())
  let result = try director.go("last")
  if seconds >= 4 {
    #expect(result["problems"] == nil)
    #expect(director.state.props.first?.calls["fill"]?.values["entries"] == .text("A\nB"))
    return
  }
  #expect(director.state.props.first?.calls == before)
  let conflicts = try #require(result["problems"] as? [String])
  #expect(
    conflicts.count == 1 && conflicts[0].hasPrefix("In slide 2:") && conflicts[0].contains("busy"))
}

@MainActor @Test func startingInTheMiddlePreservesAnUnchangedLiveDraw() throws {
  let clock = FilmClock()
  var show = try WheelShow()
  _ = try show.stage.keep(draw, lights: show.lights, addons: show.addons, now: clock.now) { _ in 5 }
  let before = show.stage.props.first?.calls
  let director = try show.director(clock)
  let json = #"""
    {"slides":[
      {"card":{"title":"First"},"commands":[["avatar.prop.call","lunch","fill",{"entries":"A\nB"}]]},
      {"card":{"title":"Second"}}
    ]}
    """#
  var deck = try DeckPlan(json).deck(pages: [], side: .right) { $0 }
  try deck.go("last")
  let issues = try #require(director.begin(deck)["problems"] as? [String])
  #expect(issues.count == 1 && issues[0].hasPrefix("In slide 1:") && issues[0].contains("busy"))
  #expect(director.state.props.first?.calls == before)
  director.close()
  var stage = director.state
  #expect(stage.props.first?.calls == before)
  #expect(throws: CommandError.self) {
    try stage.keep(draw, lights: show.lights, addons: show.addons, now: clock.now)
  }
}
