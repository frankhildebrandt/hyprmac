import Foundation
import HyprBrowserApp
import HyprBrowserKit
import HyprConfig
import Testing

@Test @MainActor func editingAnAddressSurvivesPageUpdatesAndTargetsTheOriginalWindow() throws {
  var session = BrowserSession()
  let id = try session.activate("Work")
  let tab = try session.open("https://swift.org", in: id)
  var calls: [[String]] = []
  let scene = try BrowserScene(id, of: session) { calls.append($0) }
  scene.editing = true
  scene.address = "example.com"
  try session.pageChanged(tab, in: id, address: "https://swift.org/docs", title: "Documentation")
  try scene.update(id, of: session)
  #expect(scene.address == "example.com")
  scene.submitAddress()
  #expect(calls == [["browser.navigate", id.uuidString, "example.com"]])
  #expect(!scene.editing)
}

@Test @MainActor func selectingAnotherTabEndsEditingAndClearsBlankPageAddresses() throws {
  var session = BrowserSession()
  let id = try session.activate("Work")
  try session.open("https://swift.org", in: id)
  let scene = try BrowserScene(id, of: session) { _ in }
  scene.editing = true
  scene.address = "unfinished"
  try session.open("about:blank", in: id)
  try scene.update(id, of: session)
  #expect(!scene.editing)
  #expect(scene.address.isEmpty)
}

@Test @MainActor func displayModeAndStatusUseTheSamePerWindowLuaAndManualPreferences() throws {
  try withNavigationSession { browser in
    let settings = try browserSettings("window('Docs', {mode='horizontal'})")
    try browser.start(settings: settings, waitingForActivation: true)
    try browser.execute(["browser.window.activate", "Docs"])
    func view() throws -> String? {
      let status = try browser.execute(["browser.status"]).message
      return try #require(status["windows"] as? [[String: Any]]).first?["view"] as? String
    }
    let scene = BrowserScene(
      window: browser.session.windows[0], settings: settings, profiles: browser.session.workspaces
    ) { _ in }
    #expect(scene.mode == .horizontal)
    #expect(try view() == "horizontal")
    try browser.execute(["browser.window.mode", "Docs", "content"])
    scene.update(
      window: browser.session.windows[0], settings: settings, profiles: browser.session.workspaces)
    #expect(scene.mode == .content)
    #expect(try view() == "content")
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
  let scene = try BrowserScene(window, of: session) { _ in }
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
    #expect(rows.map { $0["address"] as? String } == ["https://swift.org"])
    let scene = try BrowserScene(original.windows[0].id, of: original) { _ in }
    scene.search = "SWIFT"
    #expect(scene.matches.map(\.address) == ["https://swift.org"])
    #expect(rows.compactMap { $0["id"] as? String } == scene.matches.map(\.id.uuidString))
    #expect(browser.session == original)
  }
}

@Test @MainActor func theContentSidebarWaitsForIntentAndProtectsActiveTyping() async throws {
  var session = BrowserSession()
  let id = session.newWindow()
  let scene = try BrowserScene(
    window: session.window(id), settings: browserSettings("option('mode','content')"),
    profiles: session.workspaces
  ) { _ in }
  scene.hoverEdge(true)
  scene.hoverEdge(false)
  try await Task.sleep(for: .milliseconds(210))
  #expect(!scene.sidebarVisible)
  scene.hoverEdge(true)
  #expect(!scene.sidebarVisible)
  try await waitUntil { scene.sidebarVisible }
  scene.focusAddress()
  scene.hoverEdge(false)
  try await Task.sleep(for: .milliseconds(350))
  #expect(scene.sidebarVisible)
  scene.editing = false
  #expect(scene.sidebarVisible)
  try await waitUntil { !scene.sidebarVisible }
}

private func browserSettings(_ source: String) throws -> BrowserSettings {
  let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
  defer { try? FileManager.default.removeItem(at: url) }
  try source.write(to: url, atomically: true, encoding: .utf8)
  return try BrowserSettings.read(url)
}

@Test @MainActor func localShortcutsMatchPhysicalModifiersWithoutRegisteringGlobalKeys() throws {
  let settings = try browserSettings(
    """
    bind("cmd+t","browser.tab.new","current")
    bind({global="alt+cmd+1"}, "browser.window.activate","Docs")
    """)
  let keys = try FocusedKeys(settings.localBindings)
  #expect(keys.match(17, flags: [.command, .capsLock]) == ["browser.tab.new", "current"])
  #expect(keys.match(17, flags: [.command, .shift]) == nil)
  #expect(keys.match(18, flags: [.command, .option]) == nil)
  #expect(try FocusedKeys(BrowserSettings().localBindings).match(17, flags: .command) == nil)
}

@Test @MainActor func switchingToHorizontalTabsRemovesTheHiddenSidebarFilter() throws {
  try withNavigationSession { browser in
    try browser.execute(["browser.window.activate", "Docs"])
    try browser.execute(["browser.tab.open", "Docs", "swift.org"])
    let model = try #require(browser.session.windows.first)
    let scene = try BrowserScene(model.id, of: browser.session) { _ in }
    scene.search = "something else"
    #expect(scene.matches.isEmpty)
    try browser.execute(["browser.window.mode", "Docs", "horizontal"])
    try scene.update(model.id, of: browser.session)
    #expect(scene.matches == model.tabs)
  }
}

@Test @MainActor func openingANewTabFromAHotkeyRevealsItEvenWithASidebarFilter() throws {
  var session = BrowserSession()
  let id = session.newWindow()
  try session.open("https://swift.org", in: id)
  let scene = try BrowserScene(id, of: session) { _ in }
  scene.search = "swift"
  let new = try session.open("about:blank", in: id)
  try scene.update(id, of: session)
  #expect(scene.matches.last?.id == new)
}
