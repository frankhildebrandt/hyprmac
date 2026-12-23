import Foundation
import HyprAvatarControl
import HyprIPC
import Testing

@testable import HyprAvatarApp

private let spin = ["avatar.prop.call", "lunch", "spin"]
private let draw = ["avatar.prop.call", "lunch", "draw", "{}"]
private let fill = ["avatar.prop.call", "lunch", "fill"]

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
    let place = ["avatar.prop.set", #"{"id":"lunch","addon":"lucky-wheel"}"#]
    try stage.apply(place, lights: lights, addons: addons)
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
  let place = ["avatar.prop.set", #"{"id":"lunch","addon":"lucky-wheel"}"#]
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
