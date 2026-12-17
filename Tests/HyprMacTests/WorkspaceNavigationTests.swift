import Testing

@testable import HyprMacKit

extension NativeDesktopTests {
  @Test func nextWorkspaceCyclesInNumericOrderBeforeNamedWorkspaces() throws {
    var d = Desktop()
    d.connect(screens, native: first)
    d.add("editor", on: "left")
    for name in ["web", "10", "3", "chat"] {
      d.add(name, on: "left")
      try d.execute(["window.move", name, name])
    }

    for name in ["3", "10", "chat", "web", "1"] {
      try d.execute(["workspace.next"])
      #expect(d.name == name)
    }
  }

  @Test func nextSkipsEmptyWorkspacesAndIncludesFloatingWindowsFromAnEmptyStart() throws {
    var d = Desktop()
    d.connect(screens, native: first)
    try d.execute(["workspace.focus", "3"])
    try d.execute(["workspace.focus", "4"])
    d.add("palette", on: "left")
    try d.execute(["window.set_floating", "palette", "true"])
    try d.execute(["workspace.focus", "1"])

    try d.execute(["workspace.next"])
    #expect(d.name == "4")
    #expect(d.current.focus == "palette")
    try d.execute(["workspace.next"])
    #expect(d.name == "4")
  }

  @Test func previousWrapsLocallyEvenWhenTwoMonitorsShareASpaceUUID() throws {
    var d = Desktop()
    let shared = ["left": "work", "right": "work"]
    d.connect(screens, native: shared)
    d.add("editor", on: "left")
    d.add("meeting", on: "right")
    try d.execute(["workspace.focus", "3"])
    d.add("shell", on: "left")
    try d.execute(["workspace.focus", "4"])
    d.add("browser", on: "left")
    d.connect(screens, native: second)
    d.add("mail", on: "left")
    d.connect(screens, native: shared)

    for name in ["3", "1", "4"] {
      try d.execute(["workspace.previous"])
      #expect(d.visible == ["left": name, "right": "2"])
      #expect(d.active == "left")
    }
  }

  @Test func cyclingSkipsWorkspacesContainingOnlyHiddenApplications() throws {
    var d = Desktop()
    d.connect(screens, native: first)
    d.add("shell", on: "left")
    d.add("42-10-1", on: "left")
    try d.execute(["window.move", "42-10-1", "chat"])
    d.setHiddenApplications([42])
    try d.execute(["workspace.next"])
    #expect(d.name == "1")
    d.setHiddenApplications([])
    try d.execute(["workspace.next"])
    #expect(d.name == "chat")
  }

  @Test func userMinimizedWindowsDoNotMakeAWorkspaceACycleTarget() throws {
    var d = Desktop()
    d.connect(screens, native: first)
    d.add("manual", on: "left")
    try d.execute(["window.move", "manual", "chat"])
    d.add("managed", on: "left")
    try d.execute(["window.move", "managed", "code"])

    try d.execute(["workspace.next"], excluding: ["manual"])
    #expect(d.name == "code")
    try d.execute(["workspace.previous"], excluding: ["manual"])
    #expect(d.name == "code")
  }

  @Test func returningToAMixedWorkspaceFocusesAnAvailableWindow() throws {
    var d = Desktop()
    d.connect(screens, native: first)
    d.add("shell", on: "left")
    d.add("editor", on: "left")
    d.add("chat", on: "left")
    try d.execute(["workspace.focus", "other"])

    try d.execute(["workspace.next"], excluding: ["chat"])
    #expect(d.current.focus == "editor")
    try d.execute(["workspace.last"])
    try d.execute(["workspace.last"], excluding: ["editor", "chat"])
    #expect(d.current.focus == "shell")
  }

  @Test func navigationNeverTargetsAnotherVisibleDisplayBeforeNativeAssignment() throws {
    var d = Desktop()
    d.connect(screens)
    d.add("shell", on: "left")
    d.add("mail", on: "right")

    for action in ["workspace.last", "workspace.next", "workspace.previous"] {
      try d.execute([action])
      #expect(d.active == "left")
      #expect(d.current.focus == "shell")
    }
  }
}
