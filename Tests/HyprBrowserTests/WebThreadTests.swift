import Foundation
import HyprBrowserKit
import HyprIPC
import HyprT3
import Testing

private let openWeb = ["browser.t3.open_web", "Docs"]
private let link = "https://app.t3.codes/threads/env/thread%3A123"
private let direct = "https://app.t3.codes/env/thread%3A123"
private let local = "http://127.0.0.1:62134/env/thread%3A123"
private let desktop = T3Desktop(origin: "http://127.0.0.1:62134", environmentID: "env", pid: 123)

@Test func noDesktopLeavesTheSelectedWebPageAndStoredSessionUntouched() throws {
  try withDatabase { file in
    let browser = try BrowserController(store: BrowserStore(file: file))
    try browser.execute(["browser.window.activate", "Docs"])
    try browser.execute(["browser.tab.open", "Docs", "example.org"])
    let before = browser.session
    for action in [openWeb, ["browser.location.open", "Docs"]] {
      #expect(throws: T3DesktopUnavailable.self) {
        try browser.execute(action + ["current", link])
      }
      #expect(browser.session == before)
    }
    #expect(try BrowserStore(file: file).session == before)
  }
}

@Test func confirmedWebThreadReplacesOnlyTheCurrentWebPage() throws {
  try withDatabase { file in
    let browser = try BrowserController(store: BrowserStore(file: file))
    try browser.execute(["browser.window.activate", "Docs"])
    try browser.execute(["browser.tab.open", "Docs", "example.org"])
    let window = browser.session.windows[0]
    let id = try #require(window.selection)
    let result = try browser.execute(openWeb + ["current", link], desktop: desktop)
    #expect(result.effect == .navigate(window.id, id))
    #expect(browser.session.windows[0].tabs.map(\.address) == [local])
    #expect(try BrowserStore(file: file).session == browser.session)
  }
}

@Test func existingWebThreadKeepsItsPanelAndSelectionAcrossLinkFormats() throws {
  try withDatabase { file in
    let browser = try BrowserController(store: BrowserStore(file: file))
    try browser.execute(["browser.window.activate", "Docs"])
    for address in [
      direct, "http://127.0.0.1:62135/env/thread%3A123",
      local + "/?panel=diff#file", "https://example.org",
    ] {
      try browser.execute(["browser.tab.open", "Docs", address])
    }
    let before = browser.session.windows[0]
    for input in [link, direct, "t3-thread://v2/env/thread:123", local] {
      let result = try browser.execute(openWeb + ["new", input], desktop: desktop)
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
    try browser.execute(["browser.tab.open", "Docs", local])
    try browser.execute(["browser.tab.pin", "Docs", "current", "window"])
    let pin = try #require(browser.session.windows[0].selectedTab)
    try browser.execute(["browser.workspace.create", "other"])
    try browser.execute(["browser.workspace.switch", "Docs", "other"])
    try browser.execute(["browser.tab.select", "Docs", pin.id.uuidString])
    let profile = browser.session.windows[0].workspace
    try browser.execute(openWeb + ["current", link], desktop: desktop)
    let window = browser.session.windows[0]
    #expect(window.workspace == profile)
    #expect(window.tabs.first == pin)
    #expect(window.selectedTab?.pin == nil)
    #expect(window.selectedTab?.address == local)
  }
}

@Test func locationOpenKeepsHTTPSLinksOnTheWebAndV2LinksNative() throws {
  try withDatabase { file in
    let browser = try BrowserController(store: BrowserStore(file: file))
    try browser.execute(["browser.window.activate", "Docs"])
    let action = ["browser.location.open", "Docs", "new"]
    try browser.execute(action + [link], desktop: desktop)
    try browser.execute(action + ["t3-thread://v2/env/thread:123"])
    #expect(
      browser.session.windows[0].tabs.map(\.address) == [local, "t3-thread://v2/env/thread:123"])
  }
}

@Test func locationOpenRejectsDisguisedT3RoutesWithoutChangingStoredWebPages() throws {
  try withDatabase { file in
    let browser = try BrowserController(store: BrowserStore(file: file))
    try browser.execute(["browser.window.activate", "Docs"])
    let input = "https://app.t3.codes/settings/../threads/sample/live"
    try browser.execute(["browser.tab.open", "Docs", input])
    let before = browser.session
    for address in [
      input, "https://app.t3.codes/projects/../sample/live",
      "https://app.t3.codes/settings/%2E%2E/threads/sample/live",
      "https://app.t3.codes/threads%2Fsample%2Flive",
    ] {
      for target in ["new", "current"] {
        #expect(throws: CommandError.self) {
          try browser.execute(["browser.location.open", "Docs", target, address])
        }
      }
    }
    #expect(try BrowserStore(file: file).session == before)
    #expect(browser.session == before)
  }
}

@Test func confirmingTheDisplayedThreadKeepsItsPanelWithoutNavigation() throws {
  try withDatabase { file in
    let browser = try BrowserController(store: BrowserStore(file: file))
    try browser.execute(["browser.window.activate", "Docs"])
    let address = local + "/?panel=diff#file"
    try browser.execute(["browser.tab.open", "Docs", address])
    let before = browser.session
    let current = try #require(before.windows.first?.selectedTab)
    let reply = try browser.execute(
      ["browser.location.open", "Docs", "current", address], desktop: desktop)
    #expect(reply.message["tab"] as? String == current.id.uuidString)
    #expect(reply.effect == .none)
    #expect(browser.session == before)
  }
}

@Test func locationRecognizesOnlyTheCurrentLocalThreadAndLeavesDevelopmentServersAlone() throws {
  try withDatabase { file in
    let browser = try BrowserController(store: BrowserStore(file: file))
    try browser.execute(["browser.window.activate", "Docs"])
    let action = ["browser.location.open", "Docs", "new"]
    let development = "http://127.0.0.1:62135/docs/index"
    try browser.execute(openWeb + ["new", link], desktop: desktop)
    try browser.execute(action + [development], desktop: desktop)
    try browser.execute(action + [local], desktop: desktop)
    let withoutScheme = String(local.dropFirst("http://".count))
    try browser.execute(action + [withoutScheme], desktop: desktop)
    let before = browser.session
    #expect(before.windows[0].tabs.map(\.address) == [local, development])
    #expect(before.windows[0].selection == before.windows[0].tabs.first?.id)
    for input in [
      local + "?prompt=x", local + "#token", withoutScheme + "?prompt=x",
      "http://127.0.0.1:62134/other/thread",
    ] {
      #expect(throws: InvalidLocalT3Link.self) {
        try browser.execute(action + [input], desktop: desktop)
      }
    }
    #expect(browser.session == before)
  }
}
