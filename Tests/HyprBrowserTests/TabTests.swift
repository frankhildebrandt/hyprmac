import Foundation
import HyprBrowserKit
import Testing

@Test func closingASelectedTabUsesItsNextNeighborThenThePreviousOne() throws {
  var session = BrowserSession()
  let window = session.newWindow()
  let first = try session.open("https://swift.org", in: window)
  let middle = try session.open("https://example.com", in: window)
  let last = try session.open("https://example.org", in: window)
  try session.select(middle, in: window)
  #expect(try session.window(window).selection == middle)
  try session.closeTab(middle, in: window)
  #expect(try session.window(window).selection == last)
  try session.closeTab(last, in: window)
  #expect(try session.window(window).selection == first)
  try session.closeTab(first, in: window)
  #expect(try session.window(window).selection == nil)
}

@Test func aDelayedPageUpdateTargetsItsOriginalTabEvenAfterSwitchingProfiles() throws {
  var session = BrowserSession()
  let window = session.newWindow()
  let first = try session.open("https://example.com", in: window)
  try session.createWorkspace("work")
  try session.switchWorkspace("work", in: window)
  let second = try session.open("https://swift.org", in: window)
  try session.pageChanged(first, in: window, address: "https://example.com/docs", title: "Docs")
  #expect(try session.window(window).selection == second)
  #expect(try session.window(window).tabs.first?.address == "https://swift.org")
  try session.switchWorkspace("default", in: window)
  #expect(try session.window(window).tabs.first?.title == "Docs")
  #expect(try session.window(window).tabs.first?.address == "https://example.com/docs")
}

@Test func unsupportedOrCredentialBearingAddressesNeverReachTheSession() throws {
  var session = BrowserSession()
  let window = session.newWindow()
  let id = try session.open("about:blank", in: window)
  let original = session
  for address in [
    "javascript:alert(1)", "file:///etc/hosts", "data:test", "https://", "https://a:b@example.com",
    "https://example.com\nfoo", "http://host:99999", "about:config", "my search",
  ] {
    #expect(throws: (any Error).self) { try session.open(address, in: window) }
    #expect(throws: (any Error).self) {
      try session.pageChanged(id, in: window, address: address, title: "")
    }
  }
  #expect(session == original)
}

@Test func theAddressFieldAcceptsHostnamesAndLocalDevelopmentAddresses() throws {
  var session = BrowserSession()
  let window = session.newWindow()
  try session.open("example.com/documentation", in: window)
  try session.open("localhost:8080", in: window)
  #expect(
    try session.window(window).tabs.map(\.address) == [
      "https://example.com/documentation", "http://localhost:8080",
    ])
}

@Test func backgroundTabEventsCannotBringBackAClosedTab() throws {
  var session = BrowserSession()
  let window = session.newWindow()
  let first = try session.open("https://swift.org", in: window)
  let second = try session.open("https://example.com", in: window)
  try session.closeTab(first, in: window)
  try session.pageChanged(first, in: window, address: "https://swift.org/late", title: "Late")
  #expect(try session.window(window).selection == second)
  #expect(try session.window(window).tabs.map(\.id) == [second])
}
