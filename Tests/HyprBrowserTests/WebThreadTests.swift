import Foundation
import HyprBrowserKit
import HyprIPC
import Testing

private let openWeb = ["browser.t3.open_web", "Docs"]
private let link = "https://app.t3.codes/threads/env/thread%3A123"
private let direct = "https://app.t3.codes/env/thread%3A123"

@Test func confirmedWebThreadReplacesOnlyTheCurrentWebPage() throws {
  try withDatabase { file in
    let browser = try BrowserController(store: BrowserStore(file: file))
    try browser.execute(["browser.window.activate", "Docs"])
    try browser.execute(["browser.tab.open", "Docs", "example.org"])
    let window = browser.session.windows[0]
    let id = try #require(window.selection)
    let result = try browser.execute(openWeb + ["current", link])
    #expect(result.effect == .navigate(window.id, id))
    #expect(browser.session.windows[0].tabs.map(\.address) == [direct])
    #expect(try BrowserStore(file: file).session == browser.session)
  }
}

@Test func existingWebThreadKeepsItsPanelAndSelectionAcrossLinkFormats() throws {
  try withDatabase { file in
    let browser = try BrowserController(store: BrowserStore(file: file))
    try browser.execute(["browser.window.activate", "Docs"])
    for address in [
      "https://app.t3.codes/other/thread%3A123", "https://app.t3.codes.evil.test/env/thread%3A123",
      direct + "/?panel=diff#file", "https://example.org",
    ] {
      try browser.execute(["browser.tab.open", "Docs", address])
    }
    let before = browser.session.windows[0]
    for input in [link, direct, "t3-thread://v2/env/thread:123"] {
      let result = try browser.execute(openWeb + ["new", input])
      #expect(result.effect == .none)
      #expect(browser.session.windows[0].selection == before.tabs[2].id)
      #expect(browser.session.windows[0].tabs == before.tabs)
    }
  }
}

@Test func webThreadNeverNavigatesAPinOrUsesItsForeignStorage() throws {
  try withDatabase { file in
    let browser = try BrowserController(store: BrowserStore(file: file))
    try browser.execute(["browser.window.activate", "Docs"])
    try browser.execute(["browser.tab.open", "Docs", direct])
    try browser.execute(["browser.tab.pin", "Docs", "current", "window"])
    let pin = try #require(browser.session.windows[0].selectedTab)
    try browser.execute(["browser.workspace.create", "other"])
    try browser.execute(["browser.workspace.switch", "Docs", "other"])
    try browser.execute(["browser.tab.select", "Docs", pin.id.uuidString])
    let profile = browser.session.windows[0].workspace
    try browser.execute(openWeb + ["current", link])
    let window = browser.session.windows[0]
    #expect(window.workspace == profile)
    #expect(window.tabs.first == pin)
    #expect(window.selectedTab?.pin == nil)
    #expect(window.selectedTab?.address == direct)
  }
}

@Test func locationOpenKeepsHTTPSLinksOnTheWebAndV2LinksNative() throws {
  try withDatabase { file in
    let browser = try BrowserController(store: BrowserStore(file: file))
    try browser.execute(["browser.window.activate", "Docs"])
    let action = ["browser.location.open", "Docs", "new"]
    try browser.execute(action + [link])
    try browser.execute(action + ["t3-thread://v2/env/thread:123"])
    #expect(
      browser.session.windows[0].tabs.map(\.address) == [direct, "t3-thread://v2/env/thread:123"])
  }
}
