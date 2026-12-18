import Foundation
import HyprBrowserKit
import HyprIPC
import Testing

@Test(arguments: [
  ["browser.navigate", "Docs", "swift.org.example/archive"],
  ["browser.location.open", "Docs", "current", "swift.org.example/archive"],
])
func aDifferentHostOpensANormalTabInTheSelectedPinsProfile(_ command: [String]) throws {
  try withDatabase { file in
    let browser = try BrowserController(store: BrowserStore(file: file))
    try browser.execute(["browser.window.activate", "Docs"])
    try browser.execute(["browser.tab.open", "Docs", "swift.org"])
    try browser.execute(["browser.tab.pin", "Docs", "current", "window"])
    let original = browser.session.windows[0]
    let pin = try #require(original.selection)
    try browser.execute(["browser.workspace.create", "private"])
    try browser.execute(["browser.workspace.switch", "Docs", "private"])
    try browser.execute(["browser.tab.select", "Docs", pin.uuidString])
    let opened = try browser.execute(command)
    let restored = try BrowserStore(file: file).session.windows[0]
    #expect(restored.workspace == original.workspace)
    #expect(restored.tabs.first == original.tabs.first)
    #expect(restored.tabs.last?.address == "https://swift.org.example/archive")
    #expect(restored.tabs.last?.pin == nil)
    #expect(restored.selection?.uuidString == opened.message["tab"] as? String)
  }
}

@Test(arguments: [
  ("https://work.example", "https://WORK.example:443/docs", true),
  ("https://work.example", "http://work.example/docs", false),
  ("https://work.example", "https://work.example:8443/login", false),
  ("https://work.example:8443", "https://work.example:8443/docs", true),
  ("https://work.example:8443", "https://work.example/", false),
  ("https://work.example", "https://auth.work.example/", false),
  ("http://work.example:80", "https://work.example/", true),
  ("http://work.example:8080", "https://work.example/", false),
])
func onlyTheSameWebOriginOrAStandardHTTPSUpgradeNavigatesInsideAPin(
  _ start: String, _ address: String, _ staysInPin: Bool
) throws {
  try withDatabase { file in
    let browser = try BrowserController(store: BrowserStore(file: file))
    try browser.execute(["browser.window.activate", "Docs"])
    try browser.execute(["browser.tab.open", "Docs", start])
    try browser.execute(["browser.tab.pin", "Docs", "current", "workspace"])
    let pin = try #require(browser.session.windows[0].selection)
    try browser.execute(["browser.navigate", "Docs", address])
    let window = browser.session.windows[0]
    #expect((window.selection == pin) == staysInPin)
    #expect(window.tabs.first?.pin?.start == start)
    #expect(window.tabs.first?.address == (staysInPin ? address : start))
  }
}

@Test func openingAPinStartForSignInUsesOnlyItsSavedAddressAndOriginalProfile() throws {
  try withDatabase { file in
    let browser = try BrowserController(store: BrowserStore(file: file))
    try browser.execute(["browser.window.activate", "Docs"])
    try browser.execute(["browser.tab.open", "Docs", "work.example/home"])
    try browser.execute(["browser.tab.pin", "Docs", "current", "window"])
    let source = browser.session.windows[0]
    let id = try #require(source.selection)
    try browser.execute(["browser.navigate", "Docs", "work.example/profile?state=private"])
    try browser.execute(["browser.workspace.create", "private"])
    try browser.execute(["browser.workspace.switch", "Docs", "private"])
    try browser.execute(["browser.tab.select", "Docs", id.uuidString])
    try browser.execute(["browser.tab.open_start", "Docs", "current"])
    let window = browser.session.windows[0]
    #expect(window.workspace == source.workspace)
    #expect(
      window.tabs.map(\.address) == [
        "https://work.example/profile?state=private", "https://work.example/home",
      ])
    #expect(window.selection == window.tabs.last?.id)
    #expect(window.tabs.last?.pin == nil)
    #expect(throws: CommandError.self) {
      try browser.execute(["browser.tab.open_start", "Docs", "current"])
    }
    #expect(browser.session.windows[0] == window)
  }
}

@Test func commandsAndPageChangesRespectAnUpgradedPinsCurrentHTTPSPage() throws {
  try withDatabase { file in
    let browser = try BrowserController(store: BrowserStore(file: file))
    try browser.execute(["browser.window.activate", "Docs"])
    try browser.execute(["browser.tab.open", "Docs", "http://work.example"])
    try browser.execute(["browser.tab.pin", "Docs", "current", "workspace"])
    try browser.execute(["browser.navigate", "Docs", "https://work.example/home"])
    let window = browser.session.windows[0]
    let id = try #require(window.selection)
    try browser.recordPage(id, in: window.id, address: "http://work.example/private", title: "HTTP")
    #expect(browser.session.windows[0].tabs.first?.address == "https://work.example/home")
    try browser.execute(["browser.navigate", "Docs", "http://work.example/docs"])
    #expect(browser.session.windows[0].selection != id)
    #expect(browser.session.windows[0].tabs.first?.address == "https://work.example/home")
  }
}
