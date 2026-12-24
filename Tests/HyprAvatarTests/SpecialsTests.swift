import HyprAvatarControl
import HyprIPC
import Testing

@testable import HyprAvatarApp

private func parameter(_ values: String...) -> String {
  #"{"type":"string","enum":["\#(values.joined(separator: #"",""#))"],"default":"\#(values[0])"}"#
}

private let number = #"{"type":"number","default":1}"#
private let flag = #"{"type":"boolean","default":false}"#

private func manifest(
  _ id: String, _ kind: String, _ functions: [String: String], more: String = ""
)
  -> String
{
  let list = functions.map { #""\#($0)":{"description":"\#($0)","parameters":{\#($1)}}"# }
  return #"""
    {"format":1,"id":"\#(id)","name":"\#(id)","kind":"\#(kind)","main":"main.js","prompt":"A \#(id)",
     \#(more)"functions":{\#(list.joined(separator: ","))}}
    """#
}

private let robot = manifest(
  "robot", "avatar",
  [
    "perform": #""gesture":\#(parameter("robo-wave", "nod")),"strength":\#(number)"#,
    "temper": #""mood":\#(parameter("calm", "furious"))"#,
    "posture": #""pose":\#(parameter("stand", "sit"))"#, "cry": #""on":\#(flag)"#, "blink": "",
    "mouth": #""shape":\#(parameter("aa", "O")),"hold":\#(flag)"#,
  ], more: #""gestures":["nod","bow"],"moods":["neutral","sad"],"#)

private let hall = manifest(
  "hall", "room",
  ["light": #""mood":\#(parameter("rain", "morning"))"#, "snow": #""cover":\#(number)"#])

@MainActor private func withCast(_ check: (AvatarRuntime) throws -> Void) throws {
  let fixture = try RuntimeFixture()
  defer { fixture.close() }
  try fixture.runtime.start()
  for (id, kind, manifest) in [("robot", "avatar", robot), ("hall", "room", hall)] {
    let folder = try fixture.addon(id, kind, files: ["addon.json": manifest])
    try fixture.runtime.execute(["avatar.addon.install", folder])
    fixture.questions.removeFirst().answer(true)
  }
  try check(fixture.runtime)
}

@MainActor @Test func theFigureBringsItsGestures() throws {
  try withCast { runtime in
    #expect(runtime.actions?.gestures.count == Gesture.allCases.count)
    try runtime.execute(["avatar.use", "robot"])
    let gestures = try #require(runtime.actions?.gestures)
    #expect(gestures.map(\.title) == ["Robo wave", "Nod", "Bow"])
    #expect(
      gestures[1].args == ["avatar.addon.call", "robot", "perform", #"{"gesture":"nod"}"#])
    #expect(gestures[2].args == ["avatar.gesture", "bow"])
    for gesture in gestures { try runtime.execute(gesture.args) }
    #expect(runtime.actions?.gestures.contains(where: { $0.isOn }) == false)
  }
}

@MainActor @Test func theFigureBringsItsMoods() throws {
  try withCast { runtime in
    try runtime.execute(["avatar.use", "robot"])
    let moods = try #require(runtime.actions?.moods)
    #expect(moods.map(\.title) == ["Calm", "Furious", "Neutral", "Sad"])
    try runtime.execute(moods[1].args)
    #expect(runtime.actions?.moods.map(\.isOn) == [false, true, true, false])
  }
}

@MainActor @Test func everyChoiceOfTheFigureBecomesAButton() throws {
  try withCast { runtime in
    #expect(runtime.actions?.specials.isEmpty == true)
    try runtime.execute(["avatar.use", "robot"])
    let robot = try #require(runtime.actions?.specials.first)
    #expect(robot.owner == "robot" && robot.kind == .avatar)
    #expect(robot.groups.map(\.title) == [nil, "Posture"])
    #expect(robot.groups[0].actions.map(\.title) == ["Blink", "Cry"])
    #expect(robot.groups[1].actions.map(\.title) == ["Stand", "Sit"])
    #expect(robot.groups[1].actions.map(\.isOn) == [true, false])
    #expect(robot.forms.map(\.name) == ["mouth"])
  }
}

@MainActor @Test func aSwitchTurnsOnAndOffAgain() throws {
  try withCast { runtime in
    try runtime.execute(["avatar.use", "robot"])
    @MainActor func cry() throws -> StageAction {
      try #require(runtime.actions?.specials.first?.groups[0].actions.last)
    }
    try runtime.execute(cry().args)
    let on = try cry()
    #expect(on.isOn)
    try runtime.execute(on.args)
    let off = try cry()
    #expect(!off.isOn)
  }
}

@MainActor @Test func theRoomBringsItsConfigurations() throws {
  try withCast { runtime in
    try runtime.execute(["avatar.use", "hall"])
    let hall = try #require(runtime.actions?.specials.first)
    #expect(hall.kind == .room && hall.groups.map(\.title) == ["Light"])
    try runtime.execute(hall.groups[0].actions[1].args)
    let next = try #require(runtime.actions?.specials.first)
    #expect(next.groups[0].actions.map(\.title) == ["Rain", "Morning"])
    #expect(next.groups[0].actions.map(\.isOn) == [false, true])
    #expect(next.forms.map(\.name) == ["snow"])
  }
}

@MainActor @Test func theMenuAlsoShowsTheSpecials() throws {
  try withCast { runtime in
    try runtime.execute(["avatar.use", "robot"])
    try runtime.execute(["avatar.use", "hall"])
    let menus = try MenuSection.all(#require(runtime.actions))
    #expect(menus[1].titles.contains("hall: Light") && menus[1].titles.contains("Morning"))
    #expect(menus[2].titles.contains("robot: Posture") && menus[2].titles.contains("Cry"))
  }
}

@MainActor @Test func agentsLearnWhichGesturesSuitAFigure() throws {
  try withCast { runtime in
    let addons = try runtime.execute(["avatar.addon.list"])["addons"] as? [Message]
    let robot = addons?.first { $0["addon"] as? String == "robot" }
    #expect(robot?["gestures"] as? [String] == ["nod", "bow"])
    #expect(robot?["moods"] as? [String] == ["neutral", "sad"])
  }
}

@Test(arguments: [
  (#""gestures":["fly"],"#, "avatar", "gestures"), (#""moods":"sad","#, "avatar", "moods"),
  (#""gestures":["nod"],"#, "prop", "figure"),
])
func aFigureNamesOnlySharedGesturesAndMoods(_ field: String, _ kind: String, _ hint: String) {
  let error = #expect(throws: CommandError.self) {
    try AddonManifest(manifest("robot", kind, [:], more: field))
  }
  #expect(error?.message.contains(hint) == true)
}
