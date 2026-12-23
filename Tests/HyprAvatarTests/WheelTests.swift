import Foundation
import HyprAvatarControl
import HyprIPC
import Testing

@testable import HyprAvatarApp

private let folder = URL(filePath: #filePath).deletingLastPathComponent()
  .appending(path: "../../Examples/avatar-addons/lucky-wheel").standardized

private func wheel() throws -> Addon {
  let json = try String(contentsOf: folder.appending(path: "addon.json"), encoding: .utf8)
  return Addon(manifest: try AddonManifest(json), revision: 1)
}

private let lunch = "Pizza\nSushi\nBurger\nSalat\nPasta"

@Test func onlyAPropWithTheWheelContractCanOptIn() throws {
  let json = try String(contentsOf: folder.appending(path: "addon.json"), encoding: .utf8)
  let manifest = try Wire.decode(json)
  for (key, value) in [("kind", "room"), ("behavior", "unknown")] {
    var changed = manifest
    changed[key] = value
    #expect(throws: CommandError.self) { try AddonManifest(Wire.encode(changed)) }
  }
  for key in ["fill", "spin", "draw"] {
    var functions = try #require(manifest["functions"] as? Message)
    functions[key] = nil
    var changed = manifest
    changed["functions"] = functions
    let error = #expect(throws: CommandError.self) { try AddonManifest(Wire.encode(changed)) }
    #expect(error?.message.contains(key) == true)
  }
}

@Test(arguments: [
  (#""entries": {"#, #""line": {"#, "fill"),
  (#""1\n2\n3\n4\n5\n6\n7\n8""#, #""one""#, "entries"),
  (#""maximum": 12"#, #""maximum": 8"#, "field"),
  (#""default": 1 }"#, #""default": 2 }"#, "field"),
  (#""draw": {"#, #""draw": {"parameters":{"field":{"type":"integer","default":1}},"#, "draw"),
])
func anIncompatibleWheelDeclarationNamesTheFault(_ old: String, _ new: String, _ hint: String)
  throws
{
  let json = try String(contentsOf: folder.appending(path: "addon.json"), encoding: .utf8)
  let error = #expect(throws: CommandError.self) {
    try AddonManifest(json.replacingOccurrences(of: old, with: new))
  }
  #expect(error?.message.contains(hint) == true)
}

@Test(arguments: [
  ("", "2 to 12"), ("Pizza", "2 to 12"),
  ((1...13).map(String.init).joined(separator: "\n"), "2 to 12"),
  ("Pizza\n\nSushi", "line 2"), (" \t\nSushi", "line 1"), ("Pizza\nSushi\n", "line 3"),
  ("Pizza\n1234567890123", "12 characters"),
])
func invalidEntriesExplainTheProblemAndLeaveTheWheelIntact(_ text: String, _ hint: String) throws {
  let addon = try wheel()
  var prop = Prop(id: "lunch", addon: addon)
  try prop.call("fill", Wire.encode(["entries": lunch]), of: addon)
  let before = prop
  let error = #expect(throws: CommandError.self) {
    try prop.call("fill", Wire.encode(["entries": text]), of: addon)
  }
  #expect(error?.message.contains(hint) == true, "\(error?.message ?? "")")
  #expect(prop == before)
}

@Test func aRefillKeepsWholeEmojiAndUsesOneLinePerFieldOnTheStage() throws {
  let addon = try wheel()
  var prop = Prop(id: "lunch", addon: addon)
  let row = String(repeating: "👩🏽‍💻", count: 12)
  for text in [lunch, " \t🍕  \r\n\(row) ", "🍕\r\(row)"] {
    try prop.call("fill", Wire.encode(["entries": text]), of: addon)
  }
  let fill = try #require(prop.calls["fill"])
  #expect(fill.serial == 3)
  #expect(fill.values["entries"] == .text("🍕\n" + row))
  #expect(fill.previous == fill.values)
}

@Test func fillRequiresVisibleEntriesWithinTheOriginalByteLimit() throws {
  let addon = try wheel()
  var prop = Prop(id: "lunch", addon: addon)
  let row = "👩🏽‍💻👩🏽‍💻👩🏽‍💻🍕"
  let text = Array(repeating: row, count: 10).joined(separator: "\n") + "x"
  #expect(text.utf8.count == 500)
  try prop.call("fill", Wire.encode(["entries": text]), of: addon)
  let before = prop
  for (input, reason) in [
    ("{}", "entries"), (#"{"entries":7}"#, "entries"), (#"{"entries":"A\n\u200b"}"#, "line 2"),
    (try Wire.encode(["entries": text + " "]), "500 bytes"),
  ] {
    let error = #expect(throws: CommandError.self) { try prop.call("fill", input, of: addon) }
    #expect(error?.message.contains(reason) == true, "\(input)")
    #expect(prop == before)
  }
}

@Test func aSpinChecksTheCurrentFieldCountOfItsOwnWheel() throws {
  let addon = try wheel()
  var first = Prop(id: "lunch", addon: addon)
  var second = Prop(id: "numbers", addon: addon)
  try first.call("fill", Wire.encode(["entries": lunch]), of: addon)
  for (prop, field, limit) in [(first, 6, 5), (first, 13, 5), (second, 9, 8)] {
    var changed = prop
    let error = #expect(throws: CommandError.self) {
      try changed.call("spin", Wire.encode(["field": field]), of: addon)
    }
    #expect(error?.message.contains("field as an integer from 1 to \(limit)") == true)
    #expect(changed == prop)
  }
  try first.call("spin", #"{"field":5,"turns":0}"#, of: addon)
  try second.call("spin", #"{"field":8}"#, of: addon)
  #expect(first.calls["spin"]?.values == ["field": .number(5), "turns": .number(0)])
  #expect(second.calls["spin"]?.values == ["field": .number(8), "turns": .number(5)])
}

@Test func refillingStartsAtOneWithoutPlayingAnotherSpinOrLosingTheSettings() throws {
  let addon = try wheel()
  var prop = Prop(id: "lunch", addon: addon)
  let rows = (1...12).map(String.init).joined(separator: "\n")
  try prop.call("fill", Wire.encode(["entries": rows]), of: addon)
  try prop.call("light", #"{"on":true}"#, of: addon)
  try prop.call("spin", #"{"field":12,"turns":2}"#, of: addon)
  try prop.call("fill", Wire.encode(["entries": lunch]), of: addon)
  let reset = try #require(prop.calls["spin"])
  #expect(reset.serial == 0 && reset.values["field"] == .number(1))
  #expect(reset.previous == reset.values)
  try prop.call("spin", #"{"field":3}"#, of: addon)
  #expect(prop.calls["spin"]?.previous["field"] == .number(1))
  #expect(prop.calls["spin"]?.values["turns"] == .number(2))
  #expect(prop.calls["light"]?.values["on"] == .bool(true))
}

@Test func anUnmarkedPropOwnsItsFunctionsEvenUnderTheOldWheelID() throws {
  let json = try String(contentsOf: folder.appending(path: "addon.json"), encoding: .utf8)
  var plain = try Wire.decode(json)
  plain["behavior"] = nil
  let old = Addon(manifest: try AddonManifest(Wire.encode(plain)), revision: 0)
  var prop = Prop(id: "lunch", addon: old)
  try prop.call("fill", #"{"entries":"only one"}"#, of: old)
  try prop.call("spin", #"{"field":12}"#, of: old)
  try prop.call("draw", "{}", of: old)
  #expect(prop.calls["draw"]?.serial == 1 && prop.calls["spin"]?.values["field"] == .number(12))
  let updated = prop.updated(to: try wheel())
  #expect(updated.calls["fill"]?.values["entries"] == .text("1\n2\n3\n4\n5\n6\n7\n8"))
  #expect(updated.calls["spin"]?.values["field"] == .number(1))
}

@Test func aLiveDrawChoosesOnceForTheStageTheTalkAndTheSavedScene() throws {
  let lights = LightTable()
  let addons = ["lucky-wheel": try wheel()]
  var stage = try StageState(light: "day", camera: .auto, lights: lights)
  let place = ["avatar.prop.set", #"{"id":"lunch","addon":"lucky-wheel"}"#]
  try stage.apply(place, lights: lights, addons: addons)
  stage.open(addons)
  let fill = ["avatar.prop.call", "lunch", "fill", try Wire.encode(["entries": lunch])]
  _ = try stage.keep(fill, lights: lights, addons: addons)
  let draw = ["avatar.prop.call", "lunch", "draw"]
  var draws: [ClosedRange<Int>] = []
  func pick(_ range: ClosedRange<Int>) -> Int {
    draws.append(range)
    return range.upperBound
  }
  let before = stage
  let error = #expect(throws: CommandError.self) {
    try stage.keep(draw + [#"{"field":2}"#], lights: lights, addons: addons, choosing: pick)
  }
  #expect(error?.message.contains("draw") == true && error?.message.contains("{}") == true)
  #expect(stage == before && draws.isEmpty)
  let result = try stage.keep(draw + ["{}"], lights: lights, addons: addons, choosing: pick)
  #expect(result["field"] as? Int == 5 && result["text"] as? String == "Pasta")
  let calls = try #require(stage.props.first?.calls)
  #expect(calls["spin"]?.values["field"] == .number(5))
  #expect(stage.beforeTalk(lights, addons).props.first?.calls == calls)
  stage = try JSONDecoder().decode(StageState.self, from: JSONEncoder().encode(stage))
  stage.restore(lights, addons)
  stage.close(addons)
  #expect(stage.props.first?.calls == calls)
  #expect(draws == [1...5])
}

@Test func aSpinLocksOnlyItsOwnWheelForFourSecondsOfLiveTime() throws {
  let lights = LightTable()
  let addons = ["lucky-wheel": try wheel()]
  var stage = try StageState(light: "day", camera: .auto, lights: lights)
  let now = Date.now
  for id in ["one", "two"] {
    let place = ["avatar.prop.set", #"{"id":"\#(id)","addon":"lucky-wheel"}"#]
    try stage.apply(place, lights: lights, addons: addons)
  }
  var draws = 0
  func draw(_ id: String, after seconds: Double) throws {
    _ = try stage.keep(
      ["avatar.prop.call", id, "draw", "{}"], lights: lights, addons: addons,
      now: now.addingTimeInterval(seconds)
    ) { range in
      draws += 1
      return range.lowerBound
    }
  }
  try draw("one", after: 0)
  try draw("two", after: 1)
  #expect(throws: CommandError.self) { try draw("one", after: 3.999) }
  #expect(draws == 2)
  try draw("one", after: 4)
  #expect(draws == 3)
  var replay = stage.beforeTalk(lights, addons)
  let spin = ["avatar.prop.call", "one", "spin", #"{"field":8}"#]
  try replay.apply(
    spin, lights: lights, addons: addons, now: Date(timeIntervalSinceReferenceDate: 0))
  #expect(replay.props.first?.calls["spin"]?.values["field"] == .number(8))
}
