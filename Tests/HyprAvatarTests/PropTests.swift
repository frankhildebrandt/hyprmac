import HyprAvatarControl
import HyprIPC
import Testing

@testable import HyprAvatarApp

private func addon(_ id: String, _ kind: String, _ extra: String = "") throws -> Addon {
  let json =
    #"{"format":1,"id":"\#(id)","name":"\#(id)","kind":"\#(kind)","main":"main.js","prompt":"A \#(id)"\#(extra)}"#
  return Addon(manifest: try AddonManifest(json), revision: 3)
}

private func catalog() throws -> [String: Addon] {
  let on =
    #","functions":{"switch":{"description":"Switch it","parameters":{"on":{"type":"boolean","default":false}}}}"#
  return [
    "lamp": try addon("lamp", "prop", on), "robot": try addon("robot", "avatar", on),
    "loft": try addon("loft", "room", #","scene":{"ambient":0.4}"#),
    "shed": try addon("shed", "room", on),
    "cabin": try addon(
      "cabin", "room", #","space":{"minX":-1,"maxX":2,"maxZ":0.5,"cameraDistance":3}"#),
  ]
}

private func state(after commands: [[String]]) throws -> StageState {
  let addons = try catalog()
  var state = try StageState(light: "day", camera: .full, lights: LightTable())
  for args in commands { try state.apply(args, lights: LightTable(), addons: addons) }
  return state
}

@Test func aPropIsPlacedByItsAddonAndMovedByItsID() throws {
  let placed = try state(after: [
    ["avatar.prop.set", #"{"id":"left","addon":"lamp","x":-1}"#],
    ["avatar.prop.set", #"{"id":"lamp"}"#],
    ["avatar.prop.set", #"{"id":"left","z":2,"scale":0.5}"#],
  ])
  #expect(
    placed.props.map(\.id) == ["left", "lamp"] && placed.props.map(\.addon) == ["lamp", "lamp"])
  let left = placed.props[0]
  #expect(left.x == -1 && left.z == 2 && left.scale == 0.5)
  #expect(left.source == "/addons/lamp/3/main.js")
}

@Test func aCallRemembersTheValuesBeforeIt() throws {
  let on = ["avatar.prop.call", "lamp", "switch", #"{"on":true}"#]
  let place = ["avatar.prop.set", #"{"id":"lamp"}"#]
  let before = try #require(try state(after: [place]).props[0].calls["switch"])
  #expect(before.serial == 0 && before.values == ["on": .bool(false)])
  let once = try #require(try state(after: [place, on]).props[0].calls["switch"])
  #expect(
    once.serial == 1 && once.values == ["on": .bool(true)] && once.previous == ["on": .bool(false)])
  let twice = try #require(try state(after: [place, on, on]).props[0].calls["switch"])
  #expect(twice.serial == 2 && twice.previous == ["on": .bool(true)])
}

@Test func aRoomBringsItsLightAndAFigureKeepsItsMark() throws {
  let used = try state(after: [
    ["avatar.move", "1", "0"], ["avatar.use", "robot"], ["avatar.use", "loft"],
  ])
  #expect(used.figure.addon == "robot" && used.figure.source == "/addons/robot/3/main.js")
  #expect(used.place.addon == "loft" && used.room.ambient == 0.4 && used.light == nil)
  #expect(used.avatar.x == 1)
  #expect(try state(after: [["avatar.use", "shed"]]).light == "day")
  let back = try state(after: [
    ["avatar.use", "robot"], ["avatar.use", "loft"], ["avatar.use", "axo"],
    ["avatar.use", "construct"],
  ])
  #expect(back.figure == .axo && back.place == .construct)
}

@Test(arguments: [
  ["avatar.use", "missing"], ["avatar.use", "lamp"], ["avatar.prop.set", #"{"id":"robot"}"#],
  ["avatar.prop.set", #"{"id":"lamp","addon":"robot"}"#],
  ["avatar.prop.set", #"{"id":"lamp","x":99}"#],
  ["avatar.prop.set", #"{"id":"lamp","color":"red"}"#], ["avatar.prop.remove", "missing"],
  ["avatar.addon.call", "robot", "switch", "{}"], ["avatar.addon.call", "axo", "switch", "{}"],
  ["avatar.addon.call", "lamp", "switch", "{}"],
  ["avatar.prop.call", "lamp", "explode", "{}"], ["avatar.prop.call", "missing", "switch", "{}"],
])
func aFaultyAddonCommandLeavesTheStageUntouched(_ args: [String]) throws {
  var stage = try state(after: [["avatar.prop.set", #"{"id":"lamp"}"#]])
  let before = stage
  #expect(throws: CommandError.self) {
    try stage.apply(args, lights: LightTable(), addons: catalog())
  }
  #expect(stage == before)
}

@Test func removingAnAddonClearsWhatUsedIt() throws {
  var stage = try state(after: [
    ["avatar.prop.set", #"{"id":"lamp"}"#], ["avatar.use", "robot"], ["avatar.use", "loft"],
  ])
  stage.refresh([:])
  #expect(stage.props.isEmpty && stage.figure == .axo && stage.place == .construct)
}

@Test func anUpdatedAddonKeepsItsPlaceAndTheValuesThatStillFit() throws {
  var stage = try state(after: [
    ["avatar.prop.set", #"{"id":"lamp","x":2}"#],
    ["avatar.prop.call", "lamp", "switch", #"{"on":true}"#],
  ])
  let lamp = try #require(try catalog()["lamp"])
  stage.refresh(["lamp": Addon(manifest: lamp.manifest, revision: 4)])
  #expect(stage.props[0].x == 2 && stage.props[0].source == "/addons/lamp/4/main.js")
  #expect(stage.props[0].calls["switch"]?.values == ["on": .bool(true)])
  let dimmer =
    #","functions":{"switch":{"description":"Dim","parameters":{"on":{"type":"number","default":0}}}}"#
  stage.refresh(["lamp": Addon(manifest: try addon("lamp", "prop", dimmer).manifest, revision: 5)])
  #expect(stage.props[0].calls["switch"]?.values == ["on": .number(0)])
  #expect(stage.props[0].calls["switch"]?.serial == 0)
}

@Test func theStageHoldsALimitedNumberOfProps() throws {
  let commands = (1...Prop.limit).map { ["avatar.prop.set", #"{"id":"p\#($0)","addon":"lamp"}"#] }
  var stage = try state(after: commands)
  #expect(throws: CommandError.self) {
    try stage.apply(
      ["avatar.prop.set", #"{"id":"lamp"}"#], lights: LightTable(), addons: catalog())
  }
}

@Test func aFigureAndARoomRememberTheirOwnCalls() throws {
  var stage = try state(after: [
    ["avatar.use", "robot"], ["avatar.use", "shed"],
    ["avatar.addon.call", "robot", "switch", #"{"on":true}"#],
  ])
  let figure = try #require(stage.figure.calls?["switch"])
  #expect(figure.serial == 1 && figure.values == ["on": .bool(true)])
  #expect(stage.place.calls?["switch"]?.serial == 0)
  try stage.apply(
    ["avatar.addon.call", "shed", "switch", #"{"on":true}"#], lights: LightTable(),
    addons: catalog())
  #expect(stage.place.calls?["switch"]?.values == ["on": .bool(true)])
  let robot = try #require(try catalog()["robot"])
  stage.refresh(["robot": Addon(manifest: robot.manifest, revision: 4)])
  #expect(stage.figure.source == "/addons/robot/4/main.js")
  #expect(stage.figure.calls?["switch"] == figure)
}

@Test func choosingTheSameFigureAgainKeepsItsCalls() throws {
  let on = ["avatar.addon.call", "robot", "switch", #"{"on":true}"#]
  let again = try state(after: [["avatar.use", "robot"], on, ["avatar.use", "robot"]])
  #expect(again.figure.calls?["switch"]?.serial == 1)
}

@Test(arguments: [("robot", "avatar.use"), ("lamp", "avatar.prop.call")])
func aCallToTheWrongPlaceNamesTheRightCommand(_ addon: String, _ hint: String) throws {
  var stage = try state(after: [])
  let error = #expect(throws: CommandError.self) {
    try stage.apply(
      ["avatar.addon.call", addon, "switch", "{}"], lights: LightTable(), addons: catalog())
  }
  #expect(error?.message.contains(hint) == true, "\(error?.message ?? "")")
}

@Test func aSmallRoomKeepsTheFigureBetweenItsWalls() throws {
  var stage = try state(after: [["avatar.move", "-3", "2"], ["avatar.use", "cabin"]])
  #expect(stage.avatar.x == -1 && stage.avatar.z == 0.5)
  #expect(stage.place.space?.cameraDistance == 3)
  let before = stage
  let error = #expect(throws: CommandError.self) {
    try stage.apply(["avatar.move", "2.5", "0"], lights: LightTable(), addons: catalog())
  }
  #expect(error?.message.contains("x from -1.0 to 2.0") == true, "\(error?.message ?? "")")
  #expect(stage == before)
  for args in [
    ["avatar.move", "2", "-4"], ["avatar.use", "construct"], ["avatar.move", "4", "2"],
  ] {
    try stage.apply(args, lights: LightTable(), addons: catalog())
  }
  #expect(stage.avatar.x == 4)
}
