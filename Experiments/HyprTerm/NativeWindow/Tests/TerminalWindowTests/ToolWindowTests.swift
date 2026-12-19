import Foundation
import TerminalWindow
import Testing

extension ToolSettingsTests {
  @Test @MainActor func theDefaultToolBringsBackTheSameSessionEvenAcrossTwoPendingOpens() throws {
    let settings = try read(#"tool("stats", { program = "btop" })"#)
    let stats = try #require(settings.tools.first)
    let group = TerminalWindows<TestWindow>()
    try #require(group.beginOpening())
    try #require(group.beginOpening())
    let original = try #require(group.finishOpening(for: stats) { TestWindow() })
    let id = try #require(group.id(for: original))
    original.focused = true
    try #require(group.backgroundFocused())
    #expect(group.finishOpening(for: stats) { TestWindow() } == nil)
    #expect(group.focused === original)
    #expect(group.id(for: original) == id)
    #expect(group.sessions.count == 1)
    group.closed(original)
    #expect(group.isEmpty)
    try #require(group.beginOpening())
    let next = try #require(group.finishOpening(for: stats) { TestWindow() })
    #expect(group.id(for: next) != id)
  }
}

extension ToolSettingsTests {
  @Test @MainActor func reuseOptOutCreatesMultipleWindowsWithoutMergingDistinctToolNames() throws {
    let settings = try read(
      """
      tool("edit", { program = "nvim", reuse = false })
      tool("notes", { program = "nvim", reuse = true })
      """)
    try #require(settings.tools.count == 2)
    let group = TerminalWindows<TestWindow>()
    for tool in settings.tools + settings.tools {
      try #require(group.beginOpening())
      group.finishOpening(for: tool) { TestWindow() }
    }
    #expect(group.sessions.count == 3)
    #expect(group.windows[1].focused)
    for window in group.windows { group.closed(window) }
    try #require(group.beginOpening())
    group.finishOpening(for: settings.tools[0]) { nil }
    #expect(group.isEmpty)
  }
}
extension ToolSettingsTests {
  @Test @MainActor func thePickerFindsBothTheAliasAndTheForegroundProgram() throws {
    let settings = try read(#"tool("notes", { program = "nvim" })"#)
    let group = TerminalWindows<TestWindow>()
    try #require(group.beginOpening())
    group.finishOpening(for: settings.tools.first) { TestWindow() }
    let id = try #require(group.sessions.first?.id)
    let picker = SessionPicker(sessions: group.sessions)
    picker.query = "notes"
    #expect(picker.selection == id)
    picker.describe(id, program: "nvim", directory: "~/Writing")
    picker.query = "notes nvim"
    #expect(picker.selection == id)
  }
}
