import Foundation
import HyprBrowserApp
import Testing

@Test func aBlockedRedirectStillAllowsTitleAndHistoryChangesInTheCommittedDocument() {
  let home = "https://work.example/home"
  let next = "https://work.example/inbox"
  var load = PageLoad(address: home)
  _ = load.completed(address: home, title: "Work")
  load.begin("https://work.example/forward")
  load.blockPinNavigation(start: home)
  #expect(load.observed(address: home, title: "Unread") == .changed(address: home, title: "Unread"))
  #expect(load.observed(address: next, title: "Inbox") == .changed(address: next, title: "Inbox"))
  #expect(load.canPin(next, displayed: URL(string: next)))
  #expect(load.observed(address: "https://login.example/?token=private", title: "SSO") == nil)
  #expect(load.observed(address: "https://work.example:444/private", title: "SSO") == nil)
  #expect(load.observed(address: "http://work.example/inbox", title: "Downgrade") == nil)
  #expect(load.completed(address: "https://work.example/late-response", title: "Late") == nil)
}

@Test func unpinningAfterABlockedRedirectRestoresNormalReloadForTheCurrentDocument() {
  let home = "https://work.example/home"
  let inbox = "https://work.example/inbox"
  let current = URL(string: inbox)
  var load = PageLoad(address: home)
  _ = load.completed(address: inbox, title: "Inbox")
  load.begin("https://work.example/forward?code=private")
  load.blockPinNavigation(start: home)
  #expect(load.retryAddress(current: current, failed: false, pinStart: home) == home)
  #expect(load.retryAddress(current: current, failed: false, pinStart: nil) == nil)
  #expect(load.retryAddress(current: nil, failed: true, pinStart: nil) == inbox)
}
