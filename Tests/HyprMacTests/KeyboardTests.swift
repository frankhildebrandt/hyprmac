import CoreGraphics
import Foundation
import Testing

@testable import HyprMacKit

private func keyboardDesktop() -> Desktop {
  var d = Desktop()
  d.connect(["main": CGRect(x: 0, y: 30, width: 1400, height: 1000)])
  for id in ["one", "two", "three"] { d.add(id, on: "main") }
  return d
}

@Test func arrowsFocusTheAdjacentTileInScreenCoordinates() throws {
  var d = keyboardDesktop()
  let positions = d.frames(gap: 8)
  try d.execute(["window.focus", "three"])
  try d.execute(["window.focus", "up"], frames: positions)
  #expect(d.current.focus == "two")
  try d.execute(["window.focus", "left"], frames: positions)
  #expect(d.current.focus == "one")
  try d.execute(["window.focus", "right"], frames: positions)
  #expect(d.current.focus == "two")
  try d.execute(["window.focus", "down"], frames: positions)
  #expect(d.current.focus == "three")
  #expect(d.frames(gap: 8) == positions)
}

@Test func directionalFocusSkipsHiddenAndMinimizedWindowsAndCrossesScreensWithoutWrapping() throws {
  var d = Desktop()
  d.connect([
    "left": CGRect(x: -1200, y: 50, width: 1200, height: 800),
    "main": CGRect(x: 0, y: 30, width: 1600, height: 1000),
  ])
  d.add("source", on: "left")
  d.add("hidden", on: "main")
  d.add("minimized", on: "main")
  d.add("target", on: "main")
  let positions = d.frames(gap: 8, excluding: ["minimized"])
  d.hidden = ["hidden"]
  try d.execute(["window.focus", "source"])
  try d.execute(["window.focus", "right"], frames: positions)
  #expect(d.active == "main")
  #expect(d.current.focus == "target")
  try d.execute(["window.focus", "next"], frames: positions)
  #expect(d.current.focus == "target")
  try d.execute(["window.focus", "right"], frames: positions)
  #expect(d.current.focus == "target")
  try d.execute(["window.focus", "left"], frames: positions)
  #expect(d.current.focus == "source")
}

@Test func swappingByDirectionKeepsTheGrabbedTileFocusedAndTheOtherLayoutUnchanged() throws {
  for layout in [Layout.dwindle, .master] {
    var d = keyboardDesktop()
    let other = layout == .dwindle ? "master" : "dwindle"
    try d.execute(["layout.set", other])
    let previous = d.frames(gap: 8)
    try d.execute(["layout.set", layout.rawValue])
    let original = d.frames(gap: 8)
    try d.execute(["window.swap", "focused", "up"], frames: original)
    let swapped = d.frames(gap: 8)
    #expect(swapped["three"] == original["two"])
    #expect(swapped["two"] == original["three"])
    #expect(d.current.focus == "three")
    try d.execute(["window.swap", "three", "up"], frames: swapped)
    #expect(d.frames(gap: 8) == swapped)
    try d.execute(["layout.set", other])
    #expect(d.frames(gap: 8) == previous)
  }
}

@Test func keyboardSwapsUseTheSameFourDirectionsInCLIAndMCP() throws {
  let request = try RPC.decode(Client.request(["window", "swap", "focused", "left"]))
  #expect(request["method"] as? String == "window.swap")
  let command = try Command.parse(["window.swap", "focused", "right"])
  #expect(command.tool == "window_swap")
  let schema = try #require(command.schema["inputSchema"] as? Object)
  let fields = try #require(schema["properties"] as? Object)
  let direction = try #require(fields["direction"] as? Object)
  #expect(direction["enum"] as? [String] == ["left", "right", "up", "down"])
  #expect(throws: CommandError.self) { try Command.parse(["window.swap", "focused", "north"]) }
}

@Test func monitorMoveRetilesOnlyTheSourceAndNearestVisibleDestinationAndFollowsFocus() throws {
  var d = keyboardDesktop()
  d.connect([
    "left": CGRect(x: -1000, y: 110, width: 1000, height: 840),
    "main": d.areas["main"]!, "right": CGRect(x: 1400, y: -250, width: 700, height: 1500),
  ])
  d.add("far", on: "right")
  d.add("leftTile", on: "left")
  try d.execute(["window.focus", "three"])
  let before = d.frames(gap: 8)
  try d.execute(["window.move_monitor", "focused", "left"], frames: before)
  let after = d.frames(gap: 8)
  #expect(d.active == "left")
  #expect(d.current.focus == "three")
  #expect(d.current.order == ["leftTile", "three"])
  #expect(after["far"] == before["far"])
  #expect(after["two"]?.height == 984)
  #expect(after["three"]?.maxX == -8)
  try d.execute(["window.move_monitor", "focused", "left"], frames: after)
  #expect(d.frames(gap: 8) == after)
  #expect(
    try Command.parse(["window.move_monitor", "focused", "left"]).tool == "window_move_monitor")
}

@Test func resizeStepsGrowOrShrinkTheFocusedTileEvenAtTheRightAndBottomEdges() throws {
  for layout in [Layout.dwindle, .master] {
    var d = keyboardDesktop()
    d.current.layout = layout
    let original = d.frames(gap: 8)
    let last = try #require(original["three"])
    var frames = original
    for direction in ["right", "down", "left", "up"] {
      try d.execute(["window.resize_step", "focused", direction, "40"], frames: frames)
      frames = d.frames(gap: 8)
      if direction == "down" {
        let changed = try #require(frames["three"])
        #expect(changed.maxX == last.maxX && changed.maxY == last.maxY)
        #expect(changed.width == last.width + 40 && changed.height == last.height + 40)
      }
    }
    #expect(frames == original)
  }
}

@Test func resizeStepAcceptsWholePointsAndRejectsInvalidLuaArguments() throws {
  let command = try Command.parse(["window.resize_step", "focused", "down", "40"])
  #expect(command.tool == "window_resize_step")
  let schema = try #require(command.schema["inputSchema"] as? Object)
  let fields = try #require(schema["properties"] as? Object)
  #expect((fields["points"] as? Object)?["type"] as? String == "integer")
  for bad in ["-40", "0", "1", "1.5", "nan", "true"] {
    #expect(throws: CommandError.self) {
      try Command.parse(["window.resize_step", "focused", "left", bad])
    }
  }
}

@Test func resizingAFloatingWindowKeepsItsOriginAndLeavesTilesAlone() throws {
  var d = keyboardDesktop()
  try d.execute(["window.set_floating", "three", "true"])
  let before = d.frames(gap: 8)
  let original = try #require(before["three"])
  try d.execute(["window.resize_step", "focused", "right", "40"], frames: before)
  var expected = before
  expected["three"] = CGRect(
    origin: original.origin, size: CGSize(width: original.width + 40, height: original.height))
  #expect(d.frames(gap: 8) == expected)
}
