import CoreGraphics
import Testing

@testable import HyprMacKit

extension NativeDesktopTests {
  @Test func nativeDesktopsRememberTheChosenHyprMacWorkspaceAcrossRestarts() throws {
    var d = Desktop()
    d.connect(screens, native: first)
    d.add("a", on: "left")
    try d.execute(["workspace.focus", "editor"])
    d.add("code", on: "left")
    d.connect(screens, native: second)
    try d.execute(["workspace.focus", "inbox"])
    let bytes = try Snapshot(desktop: d, session: "boot", minimized: ["a"]).data()
    var restored = try Snapshot.read(bytes, session: "boot").desktop
    restored.connect(screens, native: first)
    #expect(restored.name == "editor")
    #expect(restored.current.focus == "code")
    try restored.execute(["workspace.focus", "1"])
    #expect(restored.current.focus == "a")
    restored.connect(screens, native: second)
    #expect(restored.name == "inbox")
  }

  @Test func anOldMonitorOnlySnapshotSeparatesOffscreenWindowsWithoutLosingTheirState() throws {
    var d = Desktop()
    d.connect(screens)
    for id in ["a", "b", "c"] { d.add(id, on: "left") }
    try d.execute(["window.set_floating", "c", "true"])
    let floating = d.current.floating["c"]
    let snapshot = try Snapshot(desktop: d, session: "boot", minimized: []).data()
    var restored = try Snapshot.read(snapshot, session: "boot").desktop
    restored.connect(screens, native: first)
    let inactive = NativeDesktop(display: "left", uuid: "mail")
    for id in ["b", "c"] { restored.assign(id, to: inactive, in: monitor) }
    #expect(restored.frames(gap: 0) == ["a": monitor])
    restored.connect(screens, native: second)
    #expect(restored.current.floating["c"] == floating)
    #expect(restored.frames(gap: 0)["b"] == monitor)
    #expect(restored.visible["right"] == "2")
  }

  @Test func nativeWorkspacePreferencesSurviveANewBootWithoutReusingOldWindowIDs() throws {
    var d = Desktop()
    d.connect(screens, native: first)
    try d.execute(["layout.set", "master"])
    try d.execute(["layout.ratio", "0.61"])
    d.add("old", on: "left")
    d.connect(screens, native: second)
    let data = try Snapshot(desktop: d, session: "boot", minimized: []).data()
    var restored = try Snapshot.read(data, session: "new").desktop
    restored.connect(screens, native: first)
    #expect(restored.current.layout == .master)
    #expect(restored.current.masterRatio == 0.61)
    #expect(restored.owner(of: "old") == nil)
  }

  @Test func twoFrontWorkspacesOnTheSameNativeDesktopCannotBeRestored() throws {
    var d = Desktop()
    d.connect(screens, native: first)
    d.spaces["conflict"] = d.current
    let data = try Snapshot(desktop: d, session: "boot", minimized: []).data()
    #expect(throws: CommandError.self) { try Snapshot.read(data, session: "boot") }
  }

  @Test func anOmittedWindowOnAnotherNativeDesktopIsRetainedWhileItsAppRuns() {
    var d = Desktop()
    d.connect(screens, native: first)
    d.add("42-10-94", on: "left")
    d.add("81-20-32", on: "right")
    d.connect(screens, native: second)
    #expect(d.missingWindows(seen: [], running: [42, 81], unreadable: []) == ["81-20-32"])
    #expect(d.missingWindows(seen: [], running: [81], unreadable: [81]) == ["42-10-94"])
  }

  @Test func anUnboundBackgroundWorkspaceFromALegacySnapshotRemainsHiddenDuringMigration() throws {
    var d = Desktop()
    d.connect(screens)
    d.add("a", on: "left")
    try d.execute(["window.move", "a", "legacy"])
    d.connect(screens, native: first)
    d.assign("a", to: NativeDesktop(display: "left", uuid: "work"), in: monitor)
    #expect(d.owner(of: "a") == "legacy")
    #expect(d.frames(gap: 0).isEmpty)
    d.connect(screens, native: second)
    #expect(!d.isAvailable("legacy"))
  }

  @Test func deletingAMissionControlDesktopReleasesOnlyItsWorkspaceNames() throws {
    var d = Desktop()
    d.connect(screens, native: first)
    try d.execute(["workspace.focus", "editor"])
    d.connect(screens, native: second)
    d.retireMissingDesktops(["left": ["mail"], "right": ["chat"]])
    #expect(d.isAvailable("editor"))
    #expect(d.visible["right"] == "2")
    #expect(d.spaces["2"]?.location?.screen.uuid == "chat")
    try d.execute(["workspace.focus", "editor"])
    #expect(d.current.location?.screen.uuid == "mail")
  }
}
