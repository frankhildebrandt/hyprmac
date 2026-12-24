import Foundation
import HyprBrowserApp
import HyprBrowserKit
import Testing

func withNavigationSession(_ test: (BrowserController) throws -> Void) throws {
  let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
  try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false)
  defer { try? FileManager.default.removeItem(at: directory) }
  let store = try BrowserStore(file: directory.appendingPathComponent("session.sqlite3"))
  try test(BrowserController(store: store))
}

/// The pin of a tab that was pinned across all profiles at this address.
func windowPin(_ address: String) throws -> BrowserPin {
  var session = BrowserSession()
  let window = session.newWindow()
  let tab = try session.open(address, in: window)
  try session.pin(tab, in: window, scope: .window)
  return try #require(try session.window(window).selectedTab?.pin)
}

@Test func pageNavigationProtectsTheProfileAndRoutesNewTargetsToTabs() {
  let link = URL(string: "https://swift.org")
  #expect(Navigation.route(link, target: .main) == .allow)
  #expect(Navigation.route(link, target: .newWindow) == .openTab("https://swift.org"))
  #expect(Navigation.route(URL(string: "file:///etc/hosts"), target: .main) == .cancel)
  #expect(Navigation.route(URL(string: "https://a:b@example.com"), target: .main) == .cancel)
  #expect(Navigation.route(URL(string: "javascript:alert(1)"), target: .newWindow) == .cancel)
  #expect(Navigation.route(URL(string: "about:blank"), target: .subframe) == .allow)
  #expect(Navigation.route(nil, target: .main) == .cancel)
}

@Test @MainActor func aDelayedNewTargetCannotOpenInAnotherWindowsActiveProfile() throws {
  try withNavigationSession { browser in
    try browser.execute(["browser.window.activate", "Docs"])
    try browser.execute(["browser.tab.open", "Docs", "swift.org"])
    let source = try #require(browser.session.windows.first)
    let tab = try #require(source.selection)
    let pool = PagePool(makeStore: { $0 }, makePage: { request, _ in request })
    let request = try #require(pool.page(for: source))
    #expect(request.tab == tab)
    try browser.execute(["browser.workspace.create", "work"])
    try browser.execute(["browser.workspace.switch", "Docs", "work"])
    let before = browser.session
    try browser.receive(.open("https://example.com"), from: request)
    #expect(browser.session == before)
    try browser.execute(["browser.workspace.switch", "Docs", "default"])
    try browser.receive(.open("https://example.com"), from: request)
    #expect(browser.session.windows[0].tabs.count == 2)
  }
}

@Test @MainActor func aBackgroundPageCanPublishItsTitleButCannotResurrectAClosedTab() throws {
  try withNavigationSession { browser in
    try browser.execute(["browser.window.activate", "Docs"])
    try browser.execute(["browser.tab.open", "Docs", "swift.org"])
    let pool = PagePool(makeStore: { $0 }, makePage: { request, _ in request })
    let request = try #require(pool.page(for: browser.session.windows[0]))
    try browser.execute(["browser.tab.new", "Docs"])
    let event = PageEvent.changed(address: "https://swift.org/docs", title: "Learn Swift")
    try browser.receive(event, from: request)
    let window = browser.session.windows[0]
    #expect(window.tabs[0].title == "Learn Swift")
    #expect(window.selection == window.tabs[1].id)
    try browser.execute(["browser.tab.close", "Docs", request.tab.uuidString])
    let previous = browser.session
    try browser.receive(event, from: request)
    #expect(browser.session == previous)
  }
}

@Test func retryUsesTheLatestRequestWhenWebKitStillShowsThePreviousDocument() throws {
  var load = PageLoad(address: "https://swift.org/")
  let first = URL(string: "https://swift.org/")
  #expect(load.retryAddress(current: first, failed: false) == nil)
  load.begin("https://swift.org/documentation")
  #expect(load.retryAddress(current: first, failed: true) == "https://swift.org/documentation")
  #expect(load.retryAddress(current: nil, failed: false) == "https://swift.org/documentation")
}

@Test func explicitlyRevisitingTheSameAddressPublishesItsTitleAgain() {
  let address = "https://swift.org/"
  var load = PageLoad(address: address)
  let expected = PageEvent.changed(address: address, title: "Swift")
  #expect(load.committed(address: address, title: "Swift") == expected)
  #expect(load.committed(address: address, title: "Swift") == nil)
  load.begin(address)
  #expect(load.committed(address: address, title: "Swift") == expected)
}
