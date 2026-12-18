import Foundation
import HyprBrowserControl
import HyprBrowserKit
import HyprIPC
import Testing

@Test func customPinDetailsSurviveNavigationScopeChangesAndRestart() throws {
  try withDatabase { file in
    let browser = try BrowserController(store: BrowserStore(file: file))
    try browser.execute(["browser.window.activate", "Docs"])
    try browser.execute(["browser.tab.open", "Docs", "swift.org"])
    try browser.execute(["browser.tab.pin", "Docs", "current", "workspace"])
    try browser.execute([
      "browser.tab.configure_pin", "Docs", "current", "swift.org/guide", "Handbuch", "📚",
    ])
    try browser.execute(["browser.navigate", "Docs", "swift.org/docs"])
    try browser.execute(["browser.tab.pin", "Docs", "current", "window"])
    let restarted = try BrowserController(store: BrowserStore(file: file))
    let list = try restarted.execute(["browser.tab.list", "Docs", "0"])
    let row = try #require((list.message["tabs"] as? [Message])?.first)
    let pin = try #require(row["pin"] as? Message)
    #expect(row["address"] as? String == "https://swift.org/docs")
    #expect(pin["start"] as? String == "https://swift.org/guide")
    #expect(pin["name"] as? String == "Handbuch")
    #expect(pin["icon"] as? String == "📚")
    #expect(pin["scope"] as? String == "window")
    try restarted.execute(["browser.tab.close", "Docs", "current"])
    #expect(restarted.session.windows[0].tabs.first?.address == "https://swift.org/guide")
  }
}

@Test func malformedPinDetailsAreRejectedBeforeDispatch() throws {
  let command = ["browser.tab.configure_pin", "Docs", "current"]
  for invalid in [
    ["about:blank", "Blank", "🔗"], ["file:///tmp/icon", "File", "📂"],
    ["swift.org", "Name", "https://example.com/image.png"], ["swift.org", "Name", "\n"],
    ["swift.org", "Name", "  "], ["swift.org", "Name", String(repeating: "a", count: 100)],
    ["swift.org", " bad", "📍"], ["swift.org", "bad\nname", "📍"],
  ] {
    #expect(throws: CommandError.self) { try BrowserCommand.parse(command + invalid) }
  }
  #expect(try BrowserCommand.parse(command + ["swift.org", "", "👩‍💻"]) == .configurePin)
}

@Test func editingAnUnloadedPinReplacesItsStartWithoutLoadingItAndCanClearItsLabel() throws {
  try withDatabase { file in
    let browser = try BrowserController(store: BrowserStore(file: file))
    try browser.execute(["browser.window.activate", "Docs"])
    try browser.execute(["browser.tab.open", "Docs", "swift.org"])
    let pin = try #require(browser.session.windows[0].selection?.uuidString)
    let edit = ["browser.tab.configure_pin", "Docs", pin]
    try browser.execute(["browser.tab.pin", "Docs", pin, "window"])
    try browser.execute(edit + ["swift.org", "Handbuch", "📚"])
    try browser.execute(["browser.tab.close", "Docs", pin])
    try browser.execute(edit + ["work.example/home", "", ""])
    let restored = try BrowserStore(file: file).session.windows[0]
    #expect(restored.selection == nil)
    #expect(restored.tabs.first?.pin?.isUnloaded == true)
    #expect(restored.tabs.first?.pin?.name == nil)
    #expect(restored.tabs.first?.pin?.icon == nil)
    #expect(restored.tabs.first?.address == "https://work.example/home")
  }
}

@Test func changingALivePinsStartCannotSilentlyReplaceItsCurrentSite() throws {
  try withDatabase { file in
    let browser = try BrowserController(store: BrowserStore(file: file))
    try browser.execute(["browser.window.activate", "Docs"])
    try browser.execute(["browser.tab.open", "Docs", "swift.org"])
    try browser.execute(["browser.tab.pin", "Docs", "current", "window"])
    let before = browser.session
    for start in ["other.example", "http://swift.org", "https://swift.org:444"] {
      #expect(throws: CommandError.self) {
        try browser.execute(["browser.tab.configure_pin", "Docs", "current", start, "Docs", "📚"])
      }
    }
    #expect(try BrowserStore(file: file).session == before)
    #expect(browser.session == before)
  }
}

@Test func localSearchFindsVisiblePinNamesAndStartsWithoutLeakingHiddenTabs() throws {
  try withDatabase { file in
    let browser = try BrowserController(store: BrowserStore(file: file))
    for window in ["Other", "Docs"] {
      try browser.execute(["browser.window.activate", window])
      try browser.execute(["browser.tab.open", window, "swift.org"])
      try browser.execute(["browser.tab.pin", window, "current", "window"])
      try browser.execute([
        "browser.tab.configure_pin", window, "current", "swift.org/reference", "Handbuch", "📚",
      ])
      try browser.execute(["browser.navigate", window, "swift.org/docs"])
    }
    let id = try #require(browser.session.windows.last?.selection?.uuidString)
    try browser.execute(["browser.tab.open", "Docs", "secret.example/handbuch/reference"])
    try browser.execute(["browser.tab.pin", "Docs", "current", "workspace"])
    try browser.execute(["browser.tab.open", "Docs", "private.example/handbuch/reference"])
    try browser.execute(["browser.workspace.create", "work"])
    try browser.execute(["browser.workspace.switch", "Docs", "work"])
    let original = browser.session
    for term in ["HANDBUCH", "reference", "docs"] {
      let result = try browser.execute(["browser.tab.search", "Docs", term, "0"])
      let rows = try #require(result.message["tabs"] as? [Message])
      #expect(rows.compactMap { $0["id"] as? String } == [id])
      #expect(try !Wire.encode(result.message).contains("secret.example"))
      #expect(try !Wire.encode(result.message).contains("private.example"))
    }
    let status = try Wire.encode(browser.execute(["browser.status"]).message)
    #expect(!status.contains("Handbuch"))
    #expect(!status.contains("swift.org"))
    #expect(browser.session == original)
  }
}

@Test func aPinStartThatExpandsPastTheAddressLimitCannotBreakSessionRestore() throws {
  try withDatabase { file in
    let browser = try BrowserController(store: BrowserStore(file: file))
    try browser.execute(["browser.window.activate", "Docs"])
    try browser.execute(["browser.tab.open", "Docs", "swift.org"])
    try browser.execute(["browser.tab.pin", "Docs", "current", "workspace"])
    let before = browser.session
    let address = "https://swift.org/" + String(repeating: "ä", count: 3000)
    #expect(throws: CommandError.self) {
      try browser.execute(["browser.tab.configure_pin", "Docs", "current", address, "", ""])
    }
    #expect(try BrowserStore(file: file).session == before)
  }
}
