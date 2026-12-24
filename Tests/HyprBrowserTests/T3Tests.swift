import Foundation
import HyprBrowserControl
import HyprBrowserKit
import HyprIPC
import Testing

@Test(arguments: [
  "t3-thread/v2/env/secret", "t3-thread v2/env/secret", "T3-THREAD //v2/env/id",
  "t3-thread /v2/env/secret", "oops t3-thread:v2/env/id",
  "t3-thread://v2/env/id", "https://example.test/?q=t3-thread://v2/env/id",
  "t3-thread%3A%2F%2Fv2%2Fenv%2Fsecret%",
  "https://example.test/?q=t3-thread%3A%2F%2Fv2%2Fe%2Fbad%FF",
])
func noThreadInputCanBecomeAWebSearchOrPage(_ input: String) throws {
  let search = BrowserSettings().searchEngine
  #expect(throws: CommandError.self) { try search.resolve(input) }
}

@Test(arguments: [
  "https://example.test/repos/t3-thread/issues", "https://example.test/articles/t3-thread/",
])
func aWebPathNamedT3ThreadRemainsNavigable(_ address: String) throws {
  #expect(try BrowserSettings().searchEngine.resolve(address) == address)
}

private let delegated = "thread:delegated-task:command%3Amcp%3Aabc%3Adelegate-task%3Axyz"
private let link = "t3-thread://v2/env:one/" + delegated

@Test func t3LocationOpensOpaqueSegmentsAsNativeContent() throws {
  try withController { browser in
    try browser.execute(["browser.window.activate", "Docs"])
    try browser.execute(["browser.tab.open", "Docs", "example.org"])
    try browser.execute(["browser.location.open", "Docs", "current", link])
    let tabs = browser.session.windows[0].tabs
    #expect(tabs.count == 2)
    #expect(tabs.last?.content == .t3(.init(environmentID: "env:one", threadID: delegated)))
    #expect(tabs.last?.address == link)
  }
}

@Test func t3DedicatedWindowSurvivesRenamingAndReactivationWithoutStealingTabs() throws {
  try withDatabase { file in
    let browser = try BrowserController(store: BrowserStore(file: file))
    try browser.execute(["browser.window.activate", "Docs"])
    try browser.execute(["browser.t3.open", "Docs", "tab", link])
    try browser.execute(["browser.location.open", "Docs", "new", link])
    let open = ["browser.t3.open", "Docs", "window", link]
    try browser.execute(open)
    let target = try #require(browser.session.windows.last)
    try browser.execute(["browser.window.rename", target.id.uuidString, "Review"])
    try browser.execute(["browser.window.close", "Review"])
    let restored = try BrowserController(store: BrowserStore(file: file))
    #expect(try restored.execute(open).effect == .focus(target.id))
    #expect(restored.session.windows.map { $0.tabs.count } == [1, 1])
    #expect(restored.session.windows.last?.selection == target.selection)
    try restored.execute(["browser.workspace.create", "private"])
    try restored.execute(["browser.workspace.switch", "Docs", "private"])
    try restored.execute(open)
    #expect(restored.session.windows.count == 3)
    #expect(restored.session.windows.last?.workspace == restored.session.windows[0].workspace)
    try restored.execute([
      "browser.t3.open", "Docs", "window", "t3-thread://v2/env:two/" + delegated,
    ])
    #expect(restored.session.windows.count == 4)
  }
}

@Test func t3DedicatedWindowsRespectDisabledRestoreAfterClosing() throws {
  try withConfig(#"window("Review", {restore=false})"#) { config in
    try withController { browser in
      try browser.start(settings: BrowserSettings.read(config), waitingForActivation: true)
      try browser.execute(["browser.window.activate", "Docs"])
      let open = ["browser.t3.open", "Docs", "window", link]
      try browser.execute(open)
      let review = try #require(browser.session.windows.last)
      try browser.execute(["browser.window.rename", review.id.uuidString, "Review"])
      try browser.execute(["browser.tab.open", "Review", "example.org"])
      #expect(try browser.execute(open).effect == .focus(review.id))
      try browser.execute(["browser.window.close", "Review"])
      try browser.execute(open)
      #expect(try !browser.session.window(review.id).isOpen)
      let visible = browser.session.windows.filter(\.isOpen)
      #expect(visible.flatMap(\.tabs).map(\.address) == [link])
    }
  }
}

@Test func t3WindowPinKeepsItsOwnerAndTheActiveProfileAfterUnloading() throws {
  try withDatabase { file in
    let browser = try BrowserController(store: BrowserStore(file: file))
    try browser.execute(["browser.window.activate", "Docs"])
    try browser.execute(["browser.t3.open", "Docs", "tab", link])
    let original = browser.session.windows[0]
    let id = try #require(original.selection)
    try browser.execute(["browser.tab.pin", "Docs", "current", "window"])
    try browser.execute(["browser.tab.close", "Docs", "current"])
    try browser.execute(["browser.workspace.create", "private"])
    try browser.execute(["browser.workspace.switch", "Docs", "private"])
    let restarted = try BrowserController(store: BrowserStore(file: file))
    try restarted.execute(["browser.tab.select", "Docs", id.uuidString])
    let window = restarted.session.windows[0]
    #expect(window.workspace != original.workspace)
    #expect(window.tabs.first?.pin?.workspace == original.workspace)
    #expect(window.selection == id)
    #expect(window.tabs.first?.pin?.isUnloaded == false)
    #expect(throws: CommandError.self) {
      try restarted.execute(["browser.tab.configure_pin", "Docs", "current", "example.org", "", ""])
    }
    try restarted.execute(["browser.t3.origin", "Docs"])
    try restarted.execute(["browser.navigate", "Docs", "example.org"])
    #expect(restarted.session.windows[0].tabs.map(\.address) == [link, "https://example.org"])
  }
}

@Test func t3ExistingWebRecordsWithEncodedLinksRemainReadable() throws {
  try withDatabase { file in
    let store = try BrowserStore(file: file)
    let tab = try store.update { session in
      let window = session.newWindow()
      return try session.open("https://example.test", in: window)
    }
    let old = "https://example.test/?q=t3-thread%3A%2F%2Fv2%2Fe%2Ft"
    try rewrite("$.address", to: old, in: tab, on: file)
    let restored = try BrowserStore(file: file)
    #expect(restored.session.windows.first?.tabs.first?.address == old)
  }
}

@Test func t3MixedWebAndNativeRecordsAreRejectedWithoutRepairingTheFile() throws {
  try withDatabase { file in
    let browser = try BrowserController(store: BrowserStore(file: file))
    try browser.execute(["browser.window.activate", "Docs"])
    try browser.execute(["browser.t3.open", "Docs", "tab", link])
    let tab = try #require(browser.session.windows[0].selection)
    try rewrite("$.address", to: "https://other.example", in: tab, on: file)
    let before = try Data(contentsOf: file)
    #expect(throws: (any Error).self) { try BrowserStore(file: file) }
    #expect(try Data(contentsOf: file) == before)
  }
}

@Test func t3ImplicitTargetRetainsItsLiteralPercentAndEndpointAcrossRestore() throws {
  try withDatabase { file in
    let browser = try BrowserController(store: BrowserStore(file: file))
    try browser.execute(["browser.window.activate", "Docs"])
    let window = browser.session.windows[0]
    let endpoint = try #require(URL(string: "https://t3.example/mcp"))
    let thread = "task:alpha%3A1:%"
    _ = try browser.openThread(
      .init(environmentID: nil, threadID: thread), in: window.id,
      dedicated: true, endpoint: endpoint)
    let restored = try BrowserStore(file: file)
    let tab = try #require(restored.session.windows.last?.selectedTab)
    #expect(tab.endpoint == endpoint)
    #expect(tab.address.isEmpty)
    #expect(tab.content == .t3(.init(environmentID: nil, threadID: thread)))
  }
}

/// The address of such a record names another environment than its stored IDs.
@Test func aSlashInAStoredEnvironmentIsRejected() throws {
  try withDatabase { file in
    let browser = try BrowserController(store: BrowserStore(file: file))
    try browser.execute(["browser.window.activate", "Docs"])
    try browser.execute(["browser.t3.open", "Docs", "tab", "t3-thread://v2/env/child/task"])
    #expect(try BrowserStore(file: file).session == browser.session)
    try execute(
      """
      UPDATE records SET payload = json_set(
        payload, '$.t3.environmentID', 'env/child', '$.t3.threadID', 'task')
      WHERE json_extract(payload, '$.t3') IS NOT NULL
      """, on: file)
    #expect(throws: (any Error).self) { try BrowserStore(file: file) }
  }
}
