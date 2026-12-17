import CoreGraphics
import Foundation
import Testing

@testable import HyprMacKit

private func tiledDesktop() -> Desktop {
  var d = Desktop()
  d.connect(["main": CGRect(x: 0, y: 30, width: 1400, height: 1000)])
  for id in ["one", "two", "three"] { d.add(id, on: "main") }
  return d
}

@Test func maximizingATilePreservesBothLayoutsAndRespectsTheDesktopEdge() throws {
  for layout in [Layout.dwindle, .master] {
    var d = tiledDesktop()
    d.revealDesktop(on: "main", icons: [])
    try d.execute(["layout.set", layout.rawValue])
    try d.execute(["layout.ratio", "0.38"])
    let original = d.frames(gap: 12)
    var expected = original
    expected["three"] = CGRect(x: 12, y: 42, width: 1232, height: 976)
    try d.execute(["window.maximize", "focused", "toggle"], frames: original)
    #expect(d.frames(gap: 12) == expected)
    try d.execute(["window.maximize", "focused", "toggle"], frames: expected)
    #expect(d.frames(gap: 12) == original)
  }
}

@Test func changingFocusFromTheKeyboardOrFromMacOSRestoresTheEntireWorkspace() throws {
  for method in ["next", "one", "macOS"] {
    var d = tiledDesktop()
    let original = d.frames(gap: 8)
    try d.execute(["window.maximize", "focused", "toggle"], frames: original)
    if method == "macOS" {
      d.current.focus = "one"
    } else {
      try d.execute(["window.focus", method], frames: d.frames(gap: 8))
    }
    #expect(d.current.focus == "one")
    #expect(d.frames(gap: 8) == original)
  }
}

@Test func directionalFocusUsesTheOriginalTileEvenWhenItIsCovered() throws {
  var d = tiledDesktop()
  let original = d.frames(gap: 8)
  try d.execute(["window.maximize", "focused", "toggle"], frames: original)
  let enlarged = d.frames(gap: 8)
  try d.execute(["window.focus", "right"], frames: enlarged)
  #expect(d.frames(gap: 8) == enlarged)
  try d.execute(["window.focus", "up"], frames: enlarged)
  #expect(d.current.focus == "two")
  #expect(d.frames(gap: 8) == original)
}

@Test func maximizationIsNeverRestoredFromSavedState() throws {
  var d = tiledDesktop()
  let original = d.frames(gap: 8)
  try d.execute(["window.maximize", "focused", "toggle"], frames: original)
  let data = try Snapshot(desktop: d, session: "test", minimized: []).data()
  #expect(!String(decoding: data, as: UTF8.self).contains("maximized"))
  var saved = try Snapshot.read(data, session: "test").desktop
  saved.areas = d.areas
  #expect(saved.frames(gap: 8) == original)
}

@Test func explicitMaximizeTargetsAVisibleWindowAndIsIndependentOnEachMonitor() throws {
  var d = tiledDesktop()
  d.connect(["main": d.areas["main"]!, "other": CGRect(x: 1400, y: 0, width: 900, height: 880)])
  d.add("four", on: "other")
  d.add("five", on: "other")
  let original = d.frames(gap: 8)
  for id in ["one", "one", "four"] {
    try d.execute(["window.maximize", id, "on"], frames: d.frames(gap: 8))
    #expect(d.current.focus == id)
  }
  let enlarged = d.frames(gap: 8)
  #expect(enlarged["one"]?.width == 1384)
  #expect(enlarged["four"]?.width == 884)
  try d.execute(["window.maximize", "two", "off"], frames: enlarged)
  #expect(d.frames(gap: 8) == enlarged)
  try d.execute(["window.maximize", "four", "off"], frames: enlarged)
  #expect(d.frames(gap: 8)["one"] == enlarged["one"])
  #expect(d.frames(gap: 8)["four"] == original["four"])
  try d.execute(["window.maximize", "one", "off"], frames: d.frames(gap: 8))
  #expect(d.frames(gap: 8) == original)
}

@Test func maximizeAcceptsTheSameExplicitModesInCLIAndMCP() throws {
  for mode in ["on", "off", "toggle"] {
    let request = try RPC.decode(Client.request(["window", "maximize", "focused", mode]))
    #expect(request["method"] as? String == "window.maximize")
    let command = try Command.parse(["window.maximize", "focused", mode])
    #expect(command.tool == "window_maximize")
    let schema = try #require(command.schema["inputSchema"] as? Object)
    let properties = try #require(schema["properties"] as? Object)
    let modes = try #require(properties["mode"] as? Object)
    #expect(modes["enum"] as? [String] == ["on", "off", "toggle"])
  }
  #expect(throws: CommandError.self) { try Command.parse(["window.maximize", "focused", "full"]) }
}

@Test func menuUsesTheSameToggleForMaximizingAndRestoringTheFocusedWindow() throws {
  var d = tiledDesktop()
  func label() -> String? {
    MenuActions.entries(desktop: d, enabled: true, trusted: true).first {
      $0.args == ["window.maximize", "three", "toggle"]
    }?.title
  }
  #expect(label() == "Fenster maximieren")
  try d.execute(["window.maximize", "focused", "toggle"], frames: d.frames(gap: 8))
  #expect(label() == "Aufteilung wiederherstellen")
}

@Test func explicitlyEditingTheLayoutRevealsTheResultImmediately() throws {
  for args in [
    ["layout.set", "master"], ["layout.ratio", "0.33"], ["window.swap", "focused", "up"],
    ["window.resize_step", "focused", "up", "40"], ["window.drop", "focused", "200", "300"],
  ] {
    var baseline = tiledDesktop()
    var d = baseline
    try d.execute(["window.maximize", "focused", "on"], frames: d.frames(gap: 8))
    try baseline.execute(args, frames: baseline.frames(gap: 8), gap: 8)
    try d.execute(args, frames: d.frames(gap: 8), gap: 8)
    #expect(!d.current.maximized)
    #expect(d.frames(gap: 8) == baseline.frames(gap: 8))
  }
}

@Test func hidingOrMinimizingTheEnlargedWindowPreventsItFromCoveringTheWorkspaceLater() throws {
  for reason in ["hidden", "minimized", "pause", "inactive"] {
    var d = tiledDesktop()
    let original = d.frames(gap: 8)
    try d.execute(["window.maximize", "focused", "on"], frames: original)
    if reason == "hidden" { d.hidden = ["three"] }
    let visible = d.visible
    if reason == "inactive" { d.visible = [:] }
    d.dismissMaximizedWindows(
      excluding: reason == "minimized" ? ["three"] : [], paused: reason == "pause")
    d.visible = visible
    d.hidden = []
    #expect(d.frames(gap: 8) == original)
  }
}
