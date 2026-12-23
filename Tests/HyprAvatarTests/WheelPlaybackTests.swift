import Foundation
import HyprAvatarControl
import HyprIPC
import Testing

@testable import HyprAvatarApp

private let spin = ["avatar.prop.call", "lunch", "spin"]
private let draw = ["avatar.prop.call", "lunch", "draw", "{}"]
private let fill = ["avatar.prop.call", "lunch", "fill"]
private let place = ["avatar.prop.set", #"{"id":"lunch","addon":"lucky-wheel"}"#]

private struct Show {
  let lights = LightTable()
  let addons: [String: Addon]
  var stage: StageState

  init() throws {
    let url = URL(filePath: #filePath).deletingLastPathComponent()
      .appending(path: "../../Examples/avatar-addons/lucky-wheel/addon.json").standardized
    let manifest = try AddonManifest(String(contentsOf: url, encoding: .utf8))
    addons = [manifest.id: Addon(manifest: manifest, revision: 1)]
    stage = try StageState(light: "day", camera: .auto, lights: lights)
    try stage.apply(place, lights: lights, addons: addons)
  }

  @MainActor func director(_ clock: FilmClock) throws -> Director {
    Director(
      stage, clock: clock, voice: try spokenVoice(), equipment: { (lights, addons) },
      present: { _ in }, play: { _ in })
  }
}

@Test func aDrawUsesTheStandardTurnsEvenWhenTheLastSpinHadNone() throws {
  var show = try Show()
  let command = spin + [#"{"field":3,"turns":0}"#]
  try show.stage.apply(command, lights: show.lights, addons: show.addons)
  let result = try show.stage.keep(draw, lights: show.lights, addons: show.addons) { _ in 3 }
  #expect(result["field"] as? Int == 3)
  let call = try #require(show.stage.props.first?.calls["spin"])
  #expect(call.previous["turns"] == .number(0))
  #expect(call.values["turns"] == .number(5))
}

@Test func aLiveDrawDoesNotPickASecondWinnerOnTheOriginalWheel() throws {
  var show = try Show()
  let original = fill + [#"{"entries":"A\nB\nC"}"#]
  try show.stage.apply(original, lights: show.lights, addons: show.addons)
  try show.stage.apply(spin + [#"{"field":2}"#], lights: show.lights, addons: show.addons)
  let before = show.stage.props
  show.stage.open(show.addons)
  let meals = fill + [#"{"entries":"Pizza\nSushi\nBurger"}"#]
  try show.stage.apply(meals, lights: show.lights, addons: show.addons)
  var draws = 0
  let result = try show.stage.keep(draw, lights: show.lights, addons: show.addons) { _ in
    draws += 1
    return 3
  }
  #expect(draws == 1 && result["text"] as? String == "Burger")
  #expect(show.stage.props.first?.calls["spin"]?.values["field"] == .number(3))
  show.stage.close(show.addons)
  #expect(show.stage.props == before)
}

@MainActor @Test func eachSlideThatRefillsAndSpinsSendsANewSpinToThePage() throws {
  let show = try Show()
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
  let show = try Show()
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
  let show = try Show()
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
  let director = try Show().director(FilmClock())
  let problems = try #require(director.begin(deck)["problems"] as? [String])
  #expect(problems.count == 1 && problems.first?.hasPrefix("In slide 2:") == true)
  let calls = try #require(director.state.props.first?.calls)
  #expect(calls["spin"]?.values["field"] == .number(6))
  #expect(calls["spin"]?.previous["field"] == .number(3))
  let second = try director.go("previous")
  #expect(second["problems"] as? [String] == problems)
  #expect(director.state.props.first?.calls["spin"]?.values["field"] == .number(3))
}

@MainActor @Test func aLiveDrawBeforeOpeningATalkAndEarlyPageTurnsReportTheConflict() throws {
  let clock = FilmClock()
  var show = try Show()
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
  let show = try Show()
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
  let show = try Show()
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
  let director = try Show().director(clock)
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
  var show = try Show()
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
