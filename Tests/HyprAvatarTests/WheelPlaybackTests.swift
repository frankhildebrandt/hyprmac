import Foundation
import HyprAvatarControl
import HyprIPC
import Testing

@testable import HyprAvatarApp

private let draw = ["avatar.prop.call", "lunch", "draw", "{}"]
private let place = WheelShow.place

@MainActor @Test func eachSlideThatRefillsAndSpinsSendsANewSpinToThePage() throws {
  let show = try WheelShow()
  let deck = #"""
    {"seconds":4,"slides":[
      {"card":{"title":"First"},"commands":[["avatar.prop.call","lunch","fill",{"entries":"A\nB"}],
        ["avatar.prop.call","lunch","spin",{"field":2}]]},
      {"card":{"title":"Second"},"commands":[["avatar.prop.call","lunch","fill",{"entries":"C\nD"}],
        ["avatar.prop.call","lunch","spin",{"field":2}]]}
    ]}
    """#
  let film = try script(deck, on: [place], addons: show.addons)
  let spins = try film.cues.map { cue in
    let prop = try #require((cue.state["props"] as? [Message])?.first)
    let spin = try #require((prop["calls"] as? [String: Message])?["spin"])
    #expect((spin["previous"] as? Message)?["field"] as? Int == 1)
    return try #require(spin["serial"] as? Int)
  }
  #expect(film.problems.isEmpty)
  #expect(film.cues.map(\.seconds) == [0, 4])
  #expect(spins.count == 2 && spins[0] > 0 && spins[1] > spins[0])
}

@MainActor @Test func startingATalkReportsASpinFollowedByAnImmediateRefillExactlyOnce() throws {
  let show = try WheelShow()
  let deck = #"""
    {"slides":[{"card":{"title":"First"},"commands":[
      ["avatar.prop.call","lunch","spin",{"field":3}],
      ["avatar.prop.call","lunch","fill",{"entries":"A\nB"}]
    ]}]}
    """#
  let film = try script(deck, on: [place], addons: show.addons)
  #expect(film.problems.count == 1)
  #expect(film.problems.first?.hasPrefix("In slide 1: avatar.prop.call: ") == true)
  #expect(film.problems.first?.contains("lunch is busy") == true)
  let prop = try #require((film.cues.first?.state["props"] as? [Message])?.first)
  let calls = try #require(prop["calls"] as? [String: Message])
  #expect((calls["spin"]?["values"] as? Message)?["field"] as? Int == 3)
}

@MainActor @Test(arguments: [3.999, 4.0])
func theFilmReportsAndSkipsOnlyChangesBeforeTheSpinEnds(_ seconds: Double) throws {
  let show = try WheelShow()
  let deck = #"""
    {"autoplay":true,"slides":[
      {"card":{"items":["a","b"]},"shown":1,"seconds":\#(seconds),
        "commands":[["avatar.prop.call","lunch","spin",{"field":3}]]},
      {"card":{"title":"Second"},"commands":[["avatar.prop.call","lunch","fill",{"entries":"A\nB"}]]}
    ]}
    """#
  let film = try script(deck, on: [place], addons: show.addons)
  let busy = seconds < 4
  #expect(film.cues.last?.seconds == seconds)
  #expect(film.problems.count == (busy ? 1 : 0))
  if busy {
    #expect(film.problems.first?.hasPrefix("In slide 2:") == true)
    #expect(film.problems.first?.contains("lunch is busy") == true)
  }
  let prop = try #require((film.cues.last?.state["props"] as? [Message])?.first)
  let calls = try #require(prop["calls"] as? [String: Message])
  #expect((calls["spin"]?["values"] as? Message)?["field"] as? Int == (busy ? 3 : 1))
}

@MainActor @Test func aLiveDrawBeforeOpeningATalkAndEarlyPageTurnsReportTheConflict() throws {
  let clock = FilmClock()
  var show = try WheelShow()
  _ = try show.stage.keep(draw, lights: show.lights, addons: show.addons, now: clock.now) { _ in 5 }
  let director = try show.director(clock)
  let plan = try DeckPlan(
    #"""
    {"seconds":4,"slides":[
      {"card":{"title":"First"},"commands":[["avatar.prop.call","lunch","fill",{"entries":"A\nB"}]]},
      {"card":{"title":"Second"},"commands":[["avatar.prop.call","lunch","spin",{"field":6}]]},
      {"card":{"title":"Third"},"commands":[["avatar.prop.call","lunch","spin",{"field":7}]]}
    ]}
    """#)
  let deck = try plan.deck(pages: [], side: .right) { $0 }
  let issues = try #require(director.begin(deck)["problems"] as? [String])
  #expect(issues.count == 1 && issues[0].hasPrefix("In slide 1:") && issues[0].contains("busy"))
  clock.set("early", after: 3.999) {}
  clock.set("ready", after: 4) {}
  try #require(clock.step())
  let early = try #require(director.go("next")["problems"] as? [String])
  #expect(early.count == 1 && early[0].hasPrefix("In slide 2:") && early[0].contains("busy"))
  #expect(director.state.props.first?.calls["spin"]?.values["field"] == .number(5))
  try #require(clock.step())
  #expect(try director.go("next")["problems"] == nil)
  #expect(director.state.props.first?.calls["spin"]?.values["field"] == .number(7))
}

@MainActor @Test func theRecordedWordsGiveTheWheelEnoughTimeToFinish() throws {
  let show = try WheelShow()
  let deck = #"""
    {"slides":[
      {"card":{"title":"First"},"say":"The wheel is spinning. Wait a bit.",
        "commands":[["avatar.prop.call","lunch","spin",{"field":3}]]},
      {"card":{"title":"Second"},"commands":[["avatar.prop.call","lunch","spin",{"field":5}]]}
    ]}
    """#
  let film = try script(deck, on: [place], addons: show.addons)
  #expect(try #require(film.cues.last?.seconds) >= 4)
  #expect(film.problems.isEmpty)
}

@MainActor @Test func sixEqualStepsGiveAFourSecondSpinItsFullTime() throws {
  let show = try WheelShow()
  let deck = #"""
    {"slides":[
      {"card":{"items":["a","b","c","d","e","f"]},"shown":1,"seconds":4,
        "commands":[["avatar.prop.call","lunch","spin",{"field":3}]]},
      {"card":{"title":"Second"},"commands":[["avatar.prop.call","lunch","fill",{"entries":"A\nB"}]]}
    ]}
    """#
  let film = try script(deck, on: [place], addons: show.addons)
  let second = try #require(
    film.cues.first { ($0.state["deck"] as? Message)?["slide"] as? Int == 2 })
  #expect(abs(second.seconds - 4) < 0.000_001)
  #expect(film.problems.isEmpty)
  let prop = try #require((second.state["props"] as? [Message])?.first)
  let calls = try #require(prop["calls"] as? [String: Message])
  #expect((calls["fill"]?["values"] as? Message)?["entries"] as? String == "A\nB")
  #expect((calls["spin"]?["values"] as? Message)?["field"] as? Int == 1)
}
