import Testing

@testable import HyprMacKit

extension NativeDesktopTests {
  @Test func lastTogglesBackToAnEmptyWorkspaceWithoutLosingFocusOrLayout() throws {
    var d = Desktop()
    d.connect(screens, native: first)
    d.add("shell", on: "left")
    d.add("editor", on: "left")
    try d.execute(["layout.set", "master"])
    try d.execute(["window.focus", "shell"])
    let original = d.frames(gap: 8)

    try d.execute(["workspace.focus", "empty"])
    try d.execute(["workspace.next"])
    #expect(d.name == "1")
    try d.execute(["workspace.focus", "1"])
    try d.execute(["workspace.last"])
    #expect(d.name == "empty")
    try d.execute(["workspace.last"])
    #expect(d.current.focus == "shell")
    #expect(d.current.layout == .master)
    #expect(d.frames(gap: 8) == original)
  }

  @Test(arguments: ["boot", "new-boot"])
  func lastSurvivesRestartsSeparatelyForEachDisplayAndDesktop(session: String) throws {
    var d = Desktop()
    d.connect(screens, native: first)
    try d.execute(["workspace.focus", "code"])
    try d.execute(["workspace.focus", "2"])
    try d.execute(["workspace.focus", "messages"])
    try d.execute(["workspace.focus", "code"])
    d.connect(screens, native: second)
    let mail = d.name
    try d.execute(["workspace.focus", "inbox"])

    let data = try Snapshot(desktop: d, session: "boot", minimized: []).data()
    var restored = try Snapshot.read(data, session: session).desktop
    restored.connect(screens, native: second)
    try restored.execute(["workspace.last"])
    #expect(restored.visible == ["left": mail, "right": "messages"])
    restored.connect(screens, native: first)
    try restored.execute(["workspace.last"])
    #expect(restored.visible == ["left": "1", "right": "messages"])
    try restored.execute(["workspace.focus", "messages"])
    try restored.execute(["workspace.last"])
    #expect(restored.visible == ["left": "1", "right": "2"])
  }

  @Test func lastIgnoresANameReusedOnAnotherMissionControlDesktop() throws {
    var d = Desktop()
    d.connect(screens, native: first)
    try d.execute(["workspace.focus", "code"])
    d.add("editor", on: "left")
    d.connect(screens, native: second)
    d.retireMissingDesktops(["left": ["mail"], "right": ["chat"]])
    try d.execute(["workspace.focus", "1"])
    d.connect(screens, native: first)

    try d.execute(["workspace.last"])
    #expect(d.visible == ["left": "code", "right": "2"])
    #expect(d.current.focus == "editor")
  }
}
