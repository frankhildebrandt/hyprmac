import Foundation
import HyprBrowserApp
import HyprBrowserKit
import Testing

import enum HyprBrowserControl.BrowserCommand

@Test @MainActor func theBlockedNavigationHintNamesTheOwnerAndOffersOnlyTheSavedStart() throws {
  var session = BrowserSession()
  let window = session.newWindow()
  try session.createWorkspace("Arbeit")
  try session.createWorkspace("Privat")
  try session.switchWorkspace("Arbeit", in: window)
  let pin = try session.open("work.example/home?secret=value", in: window)
  try session.pin(pin, in: window, scope: .window)
  try session.switchWorkspace("Privat", in: window)
  try session.select(pin, in: window)
  var calls: [[String]] = []
  let scene = BrowserScene(
    window: try session.window(window), settings: BrowserSettings(), profiles: session.workspaces
  ) { calls.append($0) }
  let message = try #require(scene.pinNavigationHint)
  #expect(message.contains("Arbeit"))
  #expect(!message.contains("secret"))
  #expect(!message.contains("Privat"))
  scene.openPinStart()
  #expect(calls == [["browser.tab.open_start", window.uuidString, pin.uuidString]])
}

@Test(arguments: BrowserMode.allCases)
@MainActor func theTabListAndLocationBarIdentifyTheWindowPinsOrigin(_ mode: BrowserMode) throws {
  try withNavigationSession { browser in
    try browser.execute(["browser.window.activate", "Docs"])
    try browser.execute(["browser.window.mode", "Docs", mode.rawValue])
    try browser.execute(["browser.tab.open", "Docs", "swift.org"])
    try browser.execute(["browser.tab.pin", "Docs", "current", "window"])
    try browser.execute([
      "browser.tab.configure_pin", "Docs", "current", "swift.org", "Handbuch", "📚",
    ])
    try browser.execute(["browser.workspace.create", "private"])
    try browser.execute(["browser.workspace.switch", "Docs", "private"])
    let scene = BrowserScene(
      window: browser.session.windows[0], settings: browser.settings,
      profiles: browser.session.workspaces
    ) { _ in }
    scene.search = "handbuch"
    let tab = try #require(scene.matches.first)
    #expect(scene.mode == mode)
    #expect(scene.tabTitle(tab) == "📚 Handbuch · default")
    scene.showLocation(.new)
    scene.location?.input = "handbuch"
    #expect(scene.locationMatches.map { scene.tabTitle($0) } == ["📚 Handbuch · default"])
  }
}

@Test(arguments: BrowserMode.allCases)
@MainActor func pinActionsAlwaysAddressTheDisplayedTabInItsOwnWindow(_ mode: BrowserMode) throws {
  try withNavigationSession { browser in
    try browser.execute(["browser.window.activate", "Docs"])
    try browser.execute(["browser.window.mode", "Docs", mode.rawValue])
    try browser.execute(["browser.tab.open", "Docs", "swift.org"])
    try browser.execute(["browser.tab.open", "Docs", "example.com"])
    let model = browser.session.windows[0]
    var calls: [[String]] = []
    let scene = BrowserScene(
      window: model, settings: browser.settings, profiles: browser.session.workspaces
    ) { calls.append($0) }
    let tab = try #require(scene.matches.first)
    scene.setPinScope(.workspace, for: tab)
    scene.setPinScope(.window, for: tab)
    scene.setPinScope(nil, for: tab)
    #expect(
      calls == [
        ["browser.tab.pin", model.id.uuidString, tab.id.uuidString, "workspace"],
        ["browser.tab.pin", model.id.uuidString, tab.id.uuidString, "window"],
        ["browser.tab.unpin", model.id.uuidString, tab.id.uuidString],
      ])
  }
}

@Test @MainActor func switchingToAPinOutsideTheSidebarFilterRevealsIt() throws {
  var session = BrowserSession()
  let window = session.newWindow()
  let pin = try session.open("swift.org", in: window)
  try session.pin(pin, in: window, scope: .window)
  try session.open("example.com", in: window)
  let scene = BrowserScene(
    window: try session.window(window), settings: BrowserSettings(), profiles: session.workspaces
  ) { _ in }
  scene.search = "example"
  try session.select(pin, in: window)
  try scene.update(
    window: session.window(window), settings: BrowserSettings(), profiles: session.workspaces)
  #expect(scene.search.isEmpty)
  #expect(scene.matches.first?.id == pin)
}

@Test @MainActor func pinActionErrorsUseTheCommandIDAndKeepDiagnosticsOutOfTheNotice() {
  let failure = NSError(
    domain: "SQLite", code: 1,
    userInfo: [
      NSLocalizedDescriptionKey: "Cannot write /private/session.sqlite"
    ])
  for command in [BrowserCommand.pin, .unpin, .configurePin, .openPinStart] {
    let notice = BrowserScene.message(for: failure, command: command)
    #expect(!notice.isEmpty)
    #expect(!notice.contains("/private"))
    #expect(!notice.contains(command.rawValue))
  }
  #expect(
    BrowserScene.message(for: failure, command: .back).hasSuffix(failure.localizedDescription))
}

@Test @MainActor func anUnpinnedSuggestionCannotBecomeAWebSearchInAnotherProfile() throws {
  var session = BrowserSession()
  let window = session.newWindow()
  let pin = try session.open("work.example/secret", in: window)
  try session.pin(pin, in: window, scope: .window)
  try session.createWorkspace("private")
  try session.switchWorkspace("private", in: window)
  try session.open("personal.example", in: window)
  let scene = BrowserScene(
    window: try session.window(window), settings: BrowserSettings(), profiles: session.workspaces
  ) { _ in Issue.record("A vanished result must not trigger navigation or a web search") }
  scene.showLocation(.new)
  scene.location?.input = "secret"
  scene.moveLocation(by: 1)
  #expect(scene.location?.selection == pin)
  try session.unpin(pin, in: window)
  try scene.update(
    window: session.window(window), settings: BrowserSettings(), profiles: session.workspaces)
  #expect(scene.location == nil)
  scene.submitLocation()
}
