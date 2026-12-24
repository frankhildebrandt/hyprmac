import Testing

@testable import HyprMacKit

@Test func tabsOfOpenBrowserWindowsArePagedAndActivateTheirWindow() async throws {
  let windows: [Object] = [
    ["id": "A", "open": true, "name": "Docs", "current": false],
    ["id": "B", "open": false, "name": "Closed", "current": false],
    ["id": "C", "open": true, "current": true],
  ]
  let pages: [[String]: Object] = [
    ["browser.status"]: ["windows": windows],
    ["browser.tab.list", "A", "0"]: [
      "tabs": [["id": "1", "title": "Swift", "address": "https://swift.org", "selected": false]],
      "next": 20,
    ],
    ["browser.tab.list", "A", "20"]: [
      "tabs": [["id": "2", "title": "", "address": "https://example.com", "selected": false]]
    ],
    ["browser.tab.list", "C", "0"]: [
      "tabs": [["id": "3", "title": "In front", "address": "about:blank", "selected": true]]
    ],
  ]
  let browser = try await BrowserTabs.read { args in
    guard let page = pages[args] else { throw CommandError("Unexpected request") }
    return page
  }
  #expect(browser.window == "C")
  #expect(browser.entries.map(\.title) == ["Swift", "https://example.com"])
  #expect(browser.entries.map(\.detail) == ["Docs", "Docs"])
  #expect(
    browser.entries.first?.steps == [
      ["browser.tab.select", "A", "1"], ["browser.window.activate", "A"],
    ])
}

@Test func aBrowserThatIsNotRunningOffersNothing() async {
  await #expect(throws: CommandError.self) {
    try await BrowserTabs.read { _ in throw CommandError("Connection refused") }
  }
}
