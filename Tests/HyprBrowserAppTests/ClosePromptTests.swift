import Foundation
import HyprBrowserApp
import HyprBrowserKit
import Testing

@Test @MainActor func theClosePromptAnswersOnlyForItsOwnUnchangedWindow() throws {
  try withNavigationSession { browser in
    try browser.execute(["browser.window.new"])
    let id = try #require(browser.session.windows.first?.id)
    try browser.execute(["browser.tab.open", "current", "swift.org"], current: id)
    try browser.execute(["browser.workspace.create", "work"])
    try browser.execute(["browser.workspace.switch", "current", "work"], current: id)
    var calls: [[String]] = []
    let scene = BrowserScene(
      window: try browser.session.window(id), settings: browser.settings,
      profiles: browser.session.workspaces
    ) { calls.append($0) }
    scene.showLocation(.new)
    let result = try browser.execute(["browser.tab.close", "current", "current"], current: id)
    guard case .closePrompt(let target, let request?) = result.effect else {
      Issue.record("Expected an explicit close prompt")
      return
    }
    #expect(target == id)
    scene.showClosePrompt(request)
    #expect(scene.location == nil)
    #expect(scene.closeRequest?.otherTabs == 1)
    scene.answerClose(discard: false)
    #expect(calls == [["browser.window.resolve_close", request.id.uuidString, "cancel"]])
    try browser.execute(["browser.tab.open", "current", "example.org"], current: id)
    try scene.update(
      window: browser.session.window(id), settings: browser.settings,
      profiles: browser.session.workspaces)
    #expect(scene.closeRequest == nil)
    scene.answerClose(discard: true)
    #expect(calls.count == 1)
  }
}

@Test @MainActor func theLuaTemplateOpensBothLocationModesAndClosesTheLastTab() throws {
  let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
    .deletingLastPathComponent().deletingLastPathComponent()
  let keys = try BrowserShortcuts(
    settings: BrowserSettings.read(root.appendingPathComponent("Examples/browser.lua")))
  let unbound = try BrowserShortcuts(settings: BrowserSettings())
  for code: UInt16 in [37, 17, 13] {
    #expect(unbound.match(code, flags: .command) == nil)
  }
  try withNavigationSession { browser in
    try browser.execute(["browser.window.new"])
    let id = try #require(browser.session.windows.first?.id)
    try browser.execute(["browser.tab.open", "current", "swift.org"], current: id)
    let address = try #require(keys.match(37, flags: .command))
    let newTab = try #require(keys.match(17, flags: .command))
    let close = try #require(keys.match(13, flags: .command))
    #expect(try browser.execute(address, current: id).effect == .location(id, .current))
    #expect(try browser.execute(newTab, current: id).effect == .location(id, .new))
    #expect(try browser.session.window(id).tabs.count == 1)
    try browser.execute(["browser.location.cancel", "current"], current: id)
    try browser.execute(close, current: id)
    #expect(browser.session.windows.isEmpty)
  }
}
