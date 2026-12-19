import Foundation
import HyprBrowserControl
import HyprBrowserKit
import HyprIPC
import Testing

private let address = "https://example.org/a?x=3&y=4#test"

@Test func eachExternalLinkOpensAFreshFocusedWindowWithJustItsOwnTab() throws {
  try withDatabase { file in
    let browser = try BrowserController(store: BrowserStore(file: file))
    try browser.start(settings: BrowserSettings(), waitingForActivation: true)
    #expect(browser.session.windows.isEmpty)
    var ids = Set<UUID>()
    for count in 1...2 {
      let result = try browser.execute(["browser.link.open", "new_window", address])
      let window = try #require(browser.session.windows.last)
      #expect(ids.insert(window.id).inserted)
      #expect(window.name == nil)
      #expect(window.isOpen)
      #expect(browser.session.windows.count == count)
      #expect(window.tabs.map(\.address) == [address])
      #expect(window.selection == window.tabs.first?.id)
      #expect(result.effect == .focus(window.id))
      #expect(result.message["window"] as? String == window.id.uuidString)
      #expect(result.message["tab"] as? String == window.selection?.uuidString)
      #expect(try BrowserStore(file: file).session == browser.session)
    }
  }
}

@Test func externalWebLinksRejectSearchTermsAndNonWebSchemesBeforeOpeningAnything() throws {
  try withDatabase { file in
    let browser = try BrowserController(store: BrowserStore(file: file))
    for value in [
      "about:blank", "example.org", "localhost:8080", "t3-thread://v2/a/b", "file:///etc/hosts",
      "ssh://example.org", "javascript:alert(1)", "https://name:pw@example.org/",
      "https://example.org\\path", "https://example.org:0", "https://example.org:65536",
      "https://example.org/hello world", "https://example.org/\u{202e}live",
      "https://example.org/\r\nnext",
      "https://example.org/" + String(repeating: "x", count: 16_384),
    ] {
      #expect(throws: CommandError.self) {
        try browser.execute(["browser.link.open", "new_window", value])
      }
    }
    #expect(browser.session.windows.isEmpty)
    #expect(try BrowserStore(file: file).session.windows.isEmpty)
  }
}

@Test func externalLinkTargetReusesTheNamedWindowAndItsProfileAfterClosing() throws {
  try withDatabase { file in
    let browser = try BrowserController(store: BrowserStore(file: file))
    let open = ["browser.link.open", "window:Terminal", address]
    try browser.execute(open)
    let id = try #require(browser.session.windows.first?.id)
    try browser.execute(["browser.workspace.create", "Personal"])
    try browser.execute(["browser.workspace.switch", "Terminal", "Personal"])
    try browser.execute(["browser.tab.open", "Terminal", "https://private.example"])
    try browser.execute(["browser.window.close", "Terminal"])
    try browser.execute(["browser.window.activate", "Another"])
    let other = try #require(browser.session.windows.last)
    let result = try browser.execute(open, current: other.id)
    #expect(result.effect == .focus(id))
    #expect(browser.session.windows.count == 2)
    let window = try browser.session.window(id)
    #expect(window.name == "Terminal")
    #expect(window.isOpen)
    #expect(window.workspace == browser.session.workspaces.last?.id)
    #expect(window.tabs.map(\.address) == ["https://private.example", address])
    #expect(window.selection == window.tabs.last?.id)
    #expect(try browser.session.window(other.id) == other)
  }
}

@Test func externalTabLinksAppendToTheLastProfileAndNeverReplaceAPin() throws {
  try withDatabase { file in
    let browser = try BrowserController(store: BrowserStore(file: file))
    let open = ["browser.link.open", "new_tab", address]
    try browser.execute(open)
    let id = try #require(browser.session.windows.first?.id)
    try browser.execute(["browser.workspace.create", "Work"])
    try browser.execute(["browser.workspace.switch", id.uuidString, "Work"])
    try browser.execute(["browser.tab.open", id.uuidString, "https://work.example"])
    try browser.execute(["browser.tab.pin", id.uuidString, "current", "window"])
    let pin = try #require(try browser.session.window(id).selectedTab)
    try browser.execute(["browser.window.activate", "Another"])
    let original = try #require(browser.session.windows.last)
    let result = try browser.execute(open, current: id)
    #expect(result.effect == .focus(id))
    #expect(browser.session.windows.count == 2)
    let window = try browser.session.window(id)
    #expect(window.workspace == browser.session.workspaces.last?.id)
    #expect(window.tabs.first == pin)
    #expect(window.tabs.last?.address == address)
    #expect(window.selectedTab?.pin == nil)
    #expect(try browser.session.window(original.id) == original)
  }
}
