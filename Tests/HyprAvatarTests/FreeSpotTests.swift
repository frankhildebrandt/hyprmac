import HyprAvatarControl
import HyprIPC
import Testing

@testable import HyprAvatarApp

private let board = [-1.1, 0, -0.3, 1.1, 1.9, 0.3]
private let chair = [-0.4, 0, -0.4, 0.4, 0.9, 0.4]
private let meter = [-0.3, 0, -0.25, 0.3, 1.4, 0.25]

/// A stage with props that nobody has measured yet.
private struct Staged {
  let addons: [String: Addon]
  var state: StageState

  init() throws {
    addons = try ["board", "chair", "meter"].reduce(into: [:]) {
      $0[$1] = Addon(manifest: try Self.manifest($1, "prop"), revision: 0)
    }
    state = try StageState(light: "day", camera: .auto, lights: LightTable())
  }

  static func manifest(_ id: String, _ kind: String, _ extra: String = "") throws -> AddonManifest {
    try AddonManifest(addonManifest(id, kind, extra))
  }

  mutating func place(_ prop: String) throws {
    try state.apply(["avatar.prop.set", prop], lights: LightTable(), addons: addons)
  }

  mutating func measure(_ id: String, _ box: [Double]) throws {
    state.measure("/addons/\(id)/0/main.js", try #require(Box(box)))
  }
}

@Test func propsWithoutAPositionFindTheirOwnFreeSpots() throws {
  var stage = try Staged()
  for (id, box) in [("board", board), ("chair", chair), ("meter", meter)] {
    try stage.place(#"{"id":"\#(id)"}"#)
    try stage.measure(id, box)
  }
  #expect(stage.state.overlaps.isEmpty)
  #expect(stage.state.props.allSatisfy { abs($0.x) < 3 && $0.z <= 0 })
}

@Test func aChosenPositionStaysAndAnOverlapIsReported() throws {
  var stage = try Staged()
  try stage.place(#"{"id":"board","x":1}"#)
  try stage.place(#"{"id":"chair","x":1.4}"#)
  try stage.measure("board", board)
  try stage.measure("chair", chair)
  #expect(stage.state.props.map(\.x) == [1, 1.4])
  #expect(stage.state.overlaps == [["axo", "board"], ["board", "chair"]])
  try stage.place(#"{"id":"chair","y":2}"#)
  #expect(stage.state.overlaps == [["axo", "board"]])
}

@Test func aPropThatWasMovedKeepsItsPositionWhenItsSizeArrives() throws {
  var stage = try Staged()
  try stage.place(#"{"id":"chair"}"#)
  try stage.place(#"{"id":"chair","x":-2}"#)
  try stage.measure("chair", chair)
  #expect(stage.state.props[0].x == -2)
}

@Test func anotherCopyOfAKnownPropStandsFreeAtOnce() throws {
  var stage = try Staged()
  try stage.place(#"{"id":"chair"}"#)
  try stage.measure("chair", chair)
  let first = stage.state.props[0]
  try stage.place(#"{"id":"second","addon":"chair","scale":2,"yaw":45}"#)
  #expect(stage.state.overlaps.isEmpty && stage.state.props[0] == first)
  try stage.measure("chair", chair)
  #expect(stage.state.overlaps.isEmpty)
}

@Test(arguments: [Display.Side.left, .right])
func aNewPropLeavesTheDisplayFree(_ side: Display.Side) throws {
  var stage = try Staged()
  stage.state.show(Display(source: "/slides/a.png", side: side))
  try stage.place(#"{"id":"board"}"#)
  try stage.measure("board", board)
  #expect((stage.state.props[0].x < 0) == (side == .right))
}

@Test func propsWithoutAChosenPositionMakeWayForTheDisplay() throws {
  var stage = try Staged()
  for id in ["a", "b", "c"] { try stage.place(#"{"id":"\#(id)","addon":"chair"}"#) }
  try stage.measure("chair", chair)
  try stage.place(#"{"id":"mine","addon":"chair","x":4.5}"#)
  let before = stage.state.props
  #expect(stage.state.freeSide == .left)
  stage.state.show(Display(source: "/slides/a.png", side: .left))
  #expect(stage.state.props.allSatisfy { $0.x > 0 } && stage.state.overlaps.isEmpty)
  #expect(stage.state.props.last == before.last)
  let after = stage.state.props
  stage.state.show(nil)
  #expect(stage.state.props == after)
}

@Test func aNewPropStaysInsideASmallRoom() throws {
  var stage = try Staged()
  let space = #","space":{"minX":-1.5,"maxX":4,"minZ":-3,"maxZ":1}"#
  stage.state.place = StageSource(
    Addon(manifest: try Staged.manifest("cabin", "room", space), revision: 0))
  for id in ["a", "b", "c"] { try stage.place(#"{"id":"\#(id)","addon":"chair"}"#) }
  try stage.measure("chair", chair)
  #expect(stage.state.overlaps.isEmpty)
  #expect(stage.state.props.allSatisfy { $0.x >= -1.1 && $0.x <= 3.6 && $0.z >= -2.6 })
}

@Test func propsMakeWayForAWideFigureThatArrivesLater() throws {
  var stage = try Staged()
  try stage.place(#"{"id":"chair"}"#)
  try stage.place(#"{"id":"meter","x":0.9}"#)
  try stage.measure("chair", chair)
  try stage.measure("meter", meter)
  stage.state.figure = StageSource(
    Addon(manifest: try Staged.manifest("speaker", "avatar"), revision: 0))
  try stage.measure("speaker", [-1.2, 0, -0.4, 1.2, 1.5, 0.4])
  #expect(stage.state.overlaps == [["speaker", "meter"]])
  #expect(stage.state.props[1].x == 0.9)
}

@Test func anUpdateOfOtherAddOnsKeepsTheSizeOfTheFigure() throws {
  var stage = try Staged()
  let speaker = Addon(manifest: try Staged.manifest("speaker", "avatar"), revision: 0)
  stage.state.figure = StageSource(speaker)
  try stage.measure("speaker", [-1.2, 0, -0.4, 1.2, 1.5, 0.4])
  stage.state.refresh(stage.addons.merging(["speaker": speaker]) { $1 })
  try stage.place(#"{"id":"chair","x":1.4}"#)
  try stage.measure("chair", chair)
  #expect(stage.state.overlaps == [["speaker", "chair"]])
}

@Test func aPropThatFitsNowhereStillStandsOnTheStage() throws {
  var stage = try Staged()
  try stage.place(#"{"id":"board"}"#)
  try stage.measure("board", [-9, 0, -20, 9, 3, 20])
  #expect(abs(stage.state.props[0].x) <= 5.8)
}

@Test(arguments: [[], [0, 0, 0, 1, 1], [0, 0, 0, .nan, 1, 1], [0, 0, 0, -1, 1, 1]])
func aBoxNeedsSixSensibleNumbers(_ numbers: [Double]) {
  #expect(Box(numbers) == nil)
}

@MainActor @Test func theRuntimeMovesAPropAsSoonAsTheStageHasMeasuredIt() throws {
  let fixture = try RuntimeFixture()
  defer { fixture.close() }
  try fixture.runtime.start()
  for id in ["board", "chair"] {
    try fixture.install(id)
    try fixture.runtime.execute(["avatar.prop.set", #"{"id":"\#(id)"}"#])
    let source = try #require(fixture.shown.last?.props.last?.source)
    fixture.runtime.measured(source, try #require(Box(id == "board" ? board : chair)))
  }
  let status = try fixture.runtime.execute(["avatar.status"])
  #expect(status["overlaps"] == nil)
  try fixture.runtime.execute(["avatar.prop.set", #"{"id":"chair","x":1.5,"z":0}"#])
  let crowded = try fixture.runtime.execute(["avatar.status"])["overlaps"] as? [[String]]
  #expect(crowded?.contains(["board", "chair"]) == true)
}
