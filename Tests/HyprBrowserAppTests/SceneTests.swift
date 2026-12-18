import Foundation
import HyprBrowserApp
import HyprBrowserKit
import Testing

@Test @MainActor func editingAnAddressSurvivesPageUpdatesAndTargetsTheOriginalWindow() throws {
  var session = BrowserSession()
  let id = try session.activate("Work")
  let tab = try session.open("https://swift.org", in: id)
  var calls: [[String]] = []
  let scene = BrowserScene(
    window: try session.window(id), settings: BrowserSettings(),
    profiles: session.workspaces
  ) { calls.append($0) }
  scene.editing = true
  scene.address = "example.com"
  try session.pageChanged(tab, in: id, address: "https://swift.org/docs", title: "Documentation")
  try scene.update(
    window: session.window(id), settings: BrowserSettings(), profiles: session.workspaces)
  #expect(scene.address == "example.com")
  scene.submitAddress()
  #expect(calls == [["browser.navigate", id.uuidString, "example.com"]])
  #expect(!scene.editing)
}

@Test @MainActor func selectingAnotherTabEndsEditingAndClearsBlankPageAddresses() throws {
  var session = BrowserSession()
  let id = try session.activate("Work")
  try session.open("https://swift.org", in: id)
  let scene = BrowserScene(
    window: try session.window(id), settings: BrowserSettings(),
    profiles: session.workspaces
  ) { _ in }
  scene.editing = true
  scene.address = "unfinished"
  try session.open("about:blank", in: id)
  try scene.update(
    window: session.window(id), settings: BrowserSettings(), profiles: session.workspaces)
  #expect(!scene.editing)
  #expect(scene.address.isEmpty)
}

@Test @MainActor func displayModeAndStatusUseTheSamePerWindowLuaAndManualPreferences() throws {
  try withNavigationSession { browser in
    try browser.execute(["browser.window.activate", "Docs"])
    try browser.execute(["browser.window.mode", "Docs", "content"])
    let model = try #require(browser.session.windows.first)
    let scene = BrowserScene(
      window: model, settings: browser.settings,
      profiles: browser.session.workspaces
    ) { _ in }
    let status = try browser.execute(["browser.status"]).message
    let summaries = try #require(status["windows"] as? [[String: Any]])
    #expect(scene.mode == .content)
    #expect(summaries.first?["view"] as? String == scene.mode.rawValue)
    #expect(!scene.sidebarVisible)
    scene.focusAddress()
    #expect(scene.sidebarVisible)
  }
}

@Test @MainActor func browserTabSearchMatchesSleepingTitlesAndURLsWithoutChangingSelection() throws
{
  var session = BrowserSession()
  let window = session.newWindow()
  let first = try session.open("https://swift.org", in: window)
  try session.pageChanged(first, in: window, address: "https://swift.org", title: "Learn Swift")
  let second = try session.open("https://example.com/docs", in: window)
  let scene = BrowserScene(
    window: try session.window(window), settings: BrowserSettings(),
    profiles: session.workspaces
  ) { _ in }
  scene.search = "LEARN"
  #expect(scene.matches.map(\.id) == [first])
  scene.search = "docs"
  #expect(scene.matches.map(\.id) == [second])
  scene.search = ""
  #expect(scene.matches.map(\.id) == [first, second])
  #expect(try session.window(window).selection == second)
}

@Test @MainActor func theCommandAPIUsesTheSameTabFilterAsTheSidebar() throws {
  try withNavigationSession { browser in
    try browser.execute(["browser.window.activate", "Docs"])
    try browser.execute(["browser.tab.open", "Docs", "swift.org"])
    try browser.execute(["browser.tab.open", "Docs", "example.com/docs"])
    let original = browser.session
    let response = try browser.execute(["browser.tab.search", "Docs", "SWIFT", "0"])
    let rows = try #require(response.message["tabs"] as? [[String: Any]])
    #expect(rows.count == 1)
    #expect(rows.first?["address"] as? String == "https://swift.org")
    #expect(browser.session == original)
  }
}

@Test @MainActor func theContentSidebarWaitsForIntentAndProtectsActiveTyping() async throws {
  var session = BrowserSession()
  let id = session.newWindow()
  let template = try modeTemplate()
  let scene = BrowserScene(
    window: try session.window(id), settings: template,
    profiles: session.workspaces
  ) { _ in }
  func waitForSidebar(visible: Bool) async throws {
    let deadline = ContinuousClock.now + .seconds(3)
    while scene.sidebarVisible != visible && .now < deadline {
      try await Task.sleep(for: .milliseconds(10))
    }
    try #require(scene.sidebarVisible == visible)
  }

  scene.hoverEdge(true)
  scene.hoverEdge(false)
  try await Task.sleep(for: .milliseconds(210))
  #expect(!scene.sidebarVisible)
  scene.hoverEdge(true)
  #expect(!scene.sidebarVisible)
  try await waitForSidebar(visible: true)
  scene.focusAddress()
  scene.hoverEdge(false)
  try await Task.sleep(for: .milliseconds(350))
  #expect(scene.sidebarVisible)
  scene.editing = false
  #expect(scene.sidebarVisible)
  try await waitForSidebar(visible: false)
}

private func modeTemplate() throws -> BrowserSettings {
  let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
  defer { try? FileManager.default.removeItem(at: url) }
  try "option('mode','content')".write(to: url, atomically: true, encoding: .utf8)
  return try BrowserSettings.read(url)
}

@Test @MainActor func localShortcutsMatchPhysicalModifiersWithoutRegisteringGlobalKeys() throws {
  let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
  defer { try? FileManager.default.removeItem(at: url) }
  try """
  bind("cmd+t","browser.tab.new","current")
  bind({global="alt+cmd+1"}, "browser.window.activate","Docs")
  """.write(to: url, atomically: true, encoding: .utf8)
  let keys = try BrowserShortcuts(settings: BrowserSettings.read(url))
  #expect(keys.match(17, flags: [.command, .capsLock]) == ["browser.tab.new", "current"])
  #expect(keys.match(17, flags: [.command, .shift]) == nil)
  #expect(keys.match(18, flags: [.command, .option]) == nil)
  #expect(try BrowserShortcuts(settings: BrowserSettings()).match(17, flags: .command) == nil)
}

@Test @MainActor func switchingToHorizontalTabsRemovesTheHiddenSidebarFilter() throws {
  try withNavigationSession { browser in
    try browser.execute(["browser.window.activate", "Docs"])
    try browser.execute(["browser.tab.open", "Docs", "swift.org"])
    let model = try #require(browser.session.windows.first)
    let scene = BrowserScene(
      window: model, settings: browser.settings,
      profiles: browser.session.workspaces
    ) { _ in }
    scene.search = "something else"
    #expect(scene.matches.isEmpty)
    try browser.execute(["browser.window.mode", "Docs", "horizontal"])
    scene.update(
      window: try browser.session.window(model.id), settings: browser.settings,
      profiles: browser.session.workspaces)
    #expect(scene.matches == model.tabs)
  }
}

@Test @MainActor func openingANewTabFromAHotkeyRevealsItEvenWithASidebarFilter() throws {
  var session = BrowserSession()
  let id = session.newWindow()
  try session.open("https://swift.org", in: id)
  let scene = BrowserScene(
    window: try session.window(id), settings: BrowserSettings(),
    profiles: session.workspaces
  ) { _ in }
  scene.search = "swift"
  let new = try session.open("about:blank", in: id)
  scene.update(
    window: try session.window(id), settings: BrowserSettings(), profiles: session.workspaces)
  #expect(scene.matches.last?.id == new)
}
