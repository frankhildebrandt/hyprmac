import Foundation
import HyprBrowserKit
import HyprIPC
import Testing

@Test func locationSearchDefaultsToDuckDuckGoAndEscapesTheWholeQuery() throws {
  let search = BrowserSettings().searchEngine
  let address = try search.resolve("  Swift + C++ & café #1?  ")
  #expect(address == "https://duckduckgo.com/?q=Swift%20%2B%20C%2B%2B%20%26%20caf%C3%A9%20%231%3F")
  #expect(try search.resolve("swift.org/docs") == "https://swift.org/docs")
  #expect(try search.resolve("localhost:9000") == "http://localhost:9000")
}

@Test func browserLuaCanSetTheSearchEndpointWithOneQueryParameter() throws {
  try withConfig(#"option("search_engine", "https://search.example/find?lang=de&text={query}")"#) {
    let search = try BrowserSettings.read($0).searchEngine
    #expect(try search.resolve("a | b") == "https://search.example/find?lang=de&text=a%20%7C%20b")
    #expect(try search.resolve("about:blank") == "about:blank")
  }
  for invalid in [
    "http://search.example/?q={query}", "https://search.example",
    "https://user:pw@example.org/?q={query}",
    "https://{query}.example/?q=a", "https://search.example/?q={query}&a={query}",
    "https://search.example/?q=1#{query}",
  ] {
    try withConfig("option('search_engine', '\(invalid)')") { url in
      #expect(throws: CommandError.self) { try BrowserSettings.read(url) }
    }
  }
}

@Test func invalidAddressesAndFilePathsAreNeverForwardedToTheSearchEngine() {
  let search = BrowserSettings().searchEngine
  for input in [
    "  ", "https://user:password@example.org", "https://", "javascript:alert(1)",
    "file:///tmp/private", "ftp://files.example", "localhost:70000",
    "/Users/frank/Documents", "~/notes", "bad\ninput",
  ] {
    #expect(throws: CommandError.self, "\(input)") { try search.resolve(input) }
  }
}

@Test func showingAndCancellingALocationDoesNotCreateATabOrChangeSelection() throws {
  try withDatabase { file in
    let browser = try BrowserController(store: BrowserStore(file: file))
    try browser.execute(["browser.window.activate", "Docs"])
    try browser.execute(["browser.tab.open", "Docs", "swift.org"])
    let before = browser.session
    let id = try #require(before.windows.first?.id)
    let show = try browser.execute(["browser.location.show", "Docs", "new"])
    #expect(show.effect == .location(id, .new))
    let cancel = try browser.execute(["browser.location.cancel", "current"], current: id)
    #expect(cancel.effect == .location(id, nil))
    #expect(browser.session == before)
    #expect(try BrowserStore(file: file).session == before)
    #expect(throws: CommandError.self) {
      try browser.execute(["browser.location.show", "Docs", "unknown"])
    }
  }
}

@Test func confirmingALocationUsesTheChosenDestinationAndLiveSearchProvider() throws {
  try withDatabase { file in
    let browser = try BrowserController(store: BrowserStore(file: file))
    try browser.execute(["browser.window.activate", "Docs"])
    try browser.execute(["browser.tab.open", "Docs", "swift.org"])
    let window = try #require(browser.session.windows.first)
    let tab = try #require(window.selection)
    let open = ["browser.location.open", "Docs"]
    let result = try browser.execute(open + ["current", "example.com"])
    #expect(result.effect == .navigate(window.id, tab))
    try withConfig(#"option("search_engine", "https://find.example/?q={query}")"#) {
      try browser.reload(from: $0)
    }
    try browser.execute(open + ["new", "swift concurrency"])
    let updated = try browser.session.window(window.id)
    #expect(
      updated.tabs.map(\.address) == [
        "https://example.com", "https://find.example/?q=swift%20concurrency",
      ])
    #expect(updated.selection == updated.tabs.last?.id)
    #expect(throws: CommandError.self) {
      try browser.execute(open + ["new", "file:///tmp/secret"])
    }
    #expect(try browser.session.window(window.id) == updated)
  }
}
