import Foundation
import HyprBrowserApp
import HyprBrowserKit
import HyprIPC
import Testing

@Test @MainActor func anExternalLinkInAWindowPinOpensInItsOwnProfileAndSwitchesToIt() throws {
  try withNavigationSession { browser in
    try browser.execute(["browser.window.activate", "Docs"])
    try browser.execute(["browser.workspace.create", "Arbeit"])
    try browser.execute(["browser.workspace.create", "Privat"])
    try browser.execute(["browser.workspace.switch", "Docs", "Arbeit"])
    try browser.execute(["browser.tab.open", "Docs", "swift.org"])
    let source = browser.session.windows[0]
    let id = try #require(source.selection)
    let pool = PagePool(makeStore: { $0 }, makePage: { request, _ in request })
    let request = try #require(pool.page(for: source))
    try browser.execute(["browser.tab.pin", "Docs", "current", "window"])
    try browser.execute(["browser.workspace.switch", "Docs", "Privat"])
    try browser.execute(["browser.tab.open", "Docs", "personal.example"])
    let personal = browser.session.windows[0]
    try browser.execute(["browser.tab.select", "Docs", id.uuidString])
    #expect(browser.session.windows[0].workspace == personal.workspace)
    try browser.receive(.open("https://external.example/document"), from: request)
    let work = browser.session.windows[0]
    #expect(work.workspace == source.workspace)
    #expect(work.tabs.map(\.address) == ["https://swift.org", "https://external.example/document"])
    #expect(work.tabs.last?.pin == nil)
    #expect(work.selection == work.tabs.last?.id)
    try browser.execute(["browser.workspace.switch", "Docs", "Privat"])
    #expect(browser.session.windows[0].selection == id)
    #expect(browser.session.windows[0].tabs == personal.tabs)
  }
}

@Test @MainActor func aRedirectReportedByWebKitCannotReplaceAPinsSavedPage() throws {
  try withNavigationSession { browser in
    try browser.execute(["browser.window.activate", "Docs"])
    try browser.execute(["browser.tab.open", "Docs", "swift.org"])
    let pool = PagePool(makeStore: { $0 }, makePage: { request, _ in request })
    let request = try #require(pool.page(for: browser.session.windows[0]))
    try browser.execute(["browser.tab.pin", "Docs", "current", "workspace"])
    let login = "https://login.example/code?token=sensitive"
    try browser.receive(.changed(address: login, title: "SSO"), from: request)
    let list = try browser.execute(["browser.tab.list", "Docs", "0"])
    #expect(try !Wire.encode(list.message).contains("sensitive"))
    #expect(browser.session.windows[0].tabs.first?.address == "https://swift.org")
    try browser.execute(["browser.tab.unpin", "Docs", "current"])
    try browser.receive(.changed(address: login, title: "SSO"), from: request)
    #expect(browser.session.windows[0].tabs.first?.address == login)
  }
}

@Test func onlyExplicitExternalGETLinksLeaveAPinForANewTab() throws {
  var session = BrowserSession()
  let window = session.newWindow()
  let tab = try session.open("https://work.example", in: window)
  try session.pin(tab, in: window, scope: .window)
  let pin = try #require(try session.window(window).tabs.first?.pin)
  let external = URL(string: "https://login.example/account")
  #expect(
    Navigation.route(
      external, target: .main, pin: pin, isLink: true, activatedLink: external?.absoluteString)
      == .openTab("https://login.example/account"))
  #expect(Navigation.route(external, target: .main, pin: pin) == .blocked)
  #expect(Navigation.route(external, target: .subframe, pin: pin) == .allow)
  #expect(
    Navigation.route(URL(string: "https://work.example/docs"), target: .main, pin: pin) == .allow)
}

@Test func aPopupCannotSwitchProfilesOrReplayAFormWithoutAnExplicitGETLink() throws {
  var session = BrowserSession()
  let window = session.newWindow()
  let tab = try session.open("https://work.example", in: window)
  try session.pin(tab, in: window, scope: .window)
  let pin = try #require(try session.window(window).tabs.first?.pin)
  let address = "https://login.example/account"
  let url = URL(string: address)
  #expect(Navigation.route(url, target: .newWindow, pin: pin) == .blocked)
  #expect(
    Navigation.route(url, target: .newWindow, pin: pin, isLink: true, activatedLink: address)
      == .openTab(address))
  for target in [Navigation.Target.newWindow, .main] {
    for method in ["POST", "PUT", nil] {
      #expect(
        Navigation.route(
          url, target: target, pin: pin, isLink: true, method: method, activatedLink: address)
          == .blocked)
    }
  }
  #expect(Navigation.route(url, target: .newWindow, method: "POST") == .cancel)
  let form = URL(string: "https://work.example/submit")
  #expect(Navigation.route(form, target: .main, pin: pin, method: "POST") == .allow)
}

@Test @MainActor func theSameLoadedPageUsesCurrentPinRulesEvenInTheBackground() throws {
  var session = BrowserSession()
  let window = session.newWindow()
  let id = try session.open("work.example", in: window)
  let pool = PagePool(makeStore: { $0 }, makePage: { request, _ in request })
  let request = try #require(pool.page(for: session.window(window)))
  let external = URL(string: "https://login.example")
  func redirect() -> Navigation {
    Navigation.route(external, target: .main, pin: request.pin(in: session))
  }
  #expect(redirect() == .allow)
  try session.pin(id, in: window, scope: .workspace)
  #expect(redirect() == .blocked)
  try session.createWorkspace("private")
  try session.switchWorkspace("private", in: window)
  #expect(redirect() == .blocked)
  try session.switchWorkspace("default", in: window)
  try session.unpin(id, in: window)
  #expect(redirect() == .allow)
}

@Test func reloadingAfterABlockedPinRedirectNeverReplaysTheRejectedAddress() {
  let start = "https://work.example/home"
  let previous = URL(string: "https://work.example/previous")
  var load = PageLoad(address: start)
  load.begin("https://work.example/authorize?code=private")
  load.reject(.blocked, pinStart: start)
  #expect(load.retryAddress(current: previous, failed: false) == start)
  #expect(load.retryAddress(current: nil, failed: true) == start)
  #expect(load.committed(address: "https://login.example/private", title: "Login") == nil)
  load.begin(start)
  #expect(load.retryAddress(current: previous, failed: false) == nil)
  #expect(load.committed(address: start, title: "Home") == .changed(address: start, title: "Home"))
}

@Test func redirectsAndHistoryCannotDowngradeAnAlreadyUpgradedHTTPPin() throws {
  var session = BrowserSession()
  let window = session.newWindow()
  let tab = try session.open("http://work.example", in: window)
  try session.pin(tab, in: window, scope: .window)
  let pin = try #require(try session.window(window).tabs.first?.pin)
  let home = URL(string: "http://work.example")
  let secure = URL(string: "https://work.example/home")
  #expect(Navigation.route(secure, target: .main, pin: pin, source: home) == .allow)
  #expect(Navigation.route(home, target: .main, pin: pin, source: secure) == .blocked)
  #expect(
    Navigation.route(URL(string: "https://work.example:444"), target: .main, pin: pin) == .blocked)
}

@Test func blockingANavigationKeepsTheHTTPSBoundaryUntilExplicitReload() throws {
  var session = BrowserSession()
  let window = session.newWindow()
  let tab = try session.open("http://work.example", in: window)
  try session.pin(tab, in: window, scope: .window)
  let pin = try #require(try session.window(window).tabs.first?.pin)
  var load = PageLoad(address: "https://work.example/dashboard")
  load.reject(.blocked, pinStart: pin.start)
  let downgrade = URL(string: "http://work.example/again")
  #expect(Navigation.route(downgrade, target: .main, pin: pin, source: load.source) == .blocked)
}

@Test func reloadingABlockedPinUsesTheStartAddressLastSavedByTheUser() {
  let previous = "https://work.example/home?state=old"
  let edited = "https://work.example/dashboard"
  var load = PageLoad(address: previous)
  load.reject(.blocked, pinStart: previous)
  #expect(load.retryAddress(current: nil, failed: false, pinStart: edited) == edited)
}

@Test func aLateRedirectOrResponseCannotResumeABlockedPinRequest() throws {
  var session = BrowserSession()
  let window = session.newWindow()
  let tab = try session.open("work.example", in: window)
  try session.pin(tab, in: window, scope: .window)
  let pin = try #require(try session.window(window).tabs.first?.pin)
  let destination = try #require(URL(string: "https://work.example/finish"))
  var load = PageLoad(address: pin.start)
  #expect(load.responsePolicy(destination, in: pin) == .allow)
  load.reject(.blocked, pinStart: pin.start)
  #expect(load.responsePolicy(destination, in: pin) == .cancel)
  load.begin(pin.start)
  #expect(load.responsePolicy(destination, in: pin) == .allow)
}
