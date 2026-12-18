import Foundation
import HyprBrowserApp
import HyprBrowserKit
import Testing

@Test func aBlockedRedirectStillAllowsTitleAndHistoryChangesInTheCommittedDocument() {
  let home = "https://work.example/home"
  let next = "https://work.example/inbox"
  var load = PageLoad(address: home)
  _ = load.committed(address: home, title: "Work")
  load.begin("https://work.example/forward")
  load.reject(.blocked, pinStart: home)
  #expect(load.observed(address: home, title: "Unread") == .changed(address: home, title: "Unread"))
  #expect(load.observed(address: next, title: "Inbox") == .changed(address: next, title: "Inbox"))
  #expect(load.canPin(next, displayed: URL(string: next)))
  #expect(load.observed(address: "https://login.example/?token=private", title: "SSO") == nil)
  #expect(load.observed(address: "https://work.example:444/private", title: "SSO") == nil)
  #expect(load.observed(address: "http://work.example/inbox", title: "Downgrade") == nil)
  #expect(load.committed(address: "https://work.example/late-response", title: "Late") == nil)
}

@Test func unpinningAfterABlockedRedirectRestoresNormalReloadForTheCurrentDocument() {
  let home = "https://work.example/home"
  let inbox = "https://work.example/inbox"
  let current = URL(string: inbox)
  var load = PageLoad(address: home)
  _ = load.committed(address: inbox, title: "Inbox")
  load.begin("https://work.example/forward?code=private")
  load.reject(.blocked, pinStart: home)
  #expect(load.retryAddress(current: current, failed: false, pinStart: home) == home)
  #expect(load.retryAddress(current: current, failed: false, pinStart: nil) == nil)
  #expect(load.retryAddress(current: nil, failed: true, pinStart: nil) == inbox)
}

@Test func aRejectedLoadCannotReportAnErrorAgainstItsSuccessor() {
  let home = "https://work.example/home"
  let first = NSObject()
  let second = NSObject()
  let error = URLError(.cannotConnectToHost)
  var load = PageLoad(address: home)
  load.started(first)
  load.reject(.blocked, pinStart: home)
  #expect(load.failure(error, for: first) == nil)
  load.begin(home)
  load.started(second)
  #expect(load.failure(error, for: first) == nil)
  #expect(load.failure(error, for: second) == error.localizedDescription)
}

@Test(arguments: ["mailto:user@example.com", "tel:+49301234", "blob:https://work.example/id"])
func anUnsupportedTargetDoesNotOfferPinSignInOrChangeReload(_ address: String) throws {
  let home = "https://work.example/home"
  let inbox = "https://work.example/inbox"
  let url = try #require(URL(string: address))
  var load = PageLoad(address: home)
  _ = load.committed(address: inbox, title: "Work")
  var session = BrowserSession()
  let window = session.newWindow()
  let tab = try session.open(home, in: window)
  try session.pin(tab, in: window, scope: .window)
  let pin = try #require(try session.window(window).selectedTab?.pin)
  let policy = Navigation.route(url, target: .main, pin: pin)
  #expect(policy == .cancel)
  let notice = load.reject(policy, target: .main, pinStart: home)
  #expect(!notice)
  #expect(load.retryAddress(current: URL(string: inbox), failed: false, pinStart: home) == nil)
}

@Test func explicitlyCancelledProvisionalLoadsDoNotBecomePageFailures() {
  let home = "https://work.example/home"
  let navigation = NSObject()
  var load = PageLoad(address: home)
  _ = load.committed(address: home, title: "Work")
  load.begin("https://work.example/forward")
  load.started(navigation)
  let notice = load.reject(.cancel, target: .main, pinStart: home)
  #expect(!notice)
  #expect(load.failure(URLError(.unsupportedURL), for: navigation) == nil)
  #expect(load.observed(address: home, title: "Unread") == .changed(address: home, title: "Unread"))
  #expect(load.retryAddress(current: URL(string: home), failed: false, pinStart: home) == nil)
}

@Test func stoppingAProvisionalLoadRestoresThePreviouslyDisplayedDocument() {
  let home = "https://work.example/home"
  let navigation = NSObject()
  var load = PageLoad(address: home)
  _ = load.committed(address: home, title: "Work")
  load.begin("https://work.example/forward")
  load.started(navigation)
  #expect(load.failure(URLError(.cancelled), for: navigation) == nil)
  #expect(load.canPin(home, displayed: URL(string: home)))
  #expect(load.observed(address: home, title: "Inbox") == .changed(address: home, title: "Inbox"))
}
