import Foundation
import HyprBrowserApp
import HyprBrowserKit
import HyprIPC
import Testing

@Test func aMaterializedTabNeedsAMatchingCommitBeforeItCanBePinned() throws {
  let first = try #require(URL(string: "https://work.example/home"))
  let next = try #require(URL(string: "https://login.example/sign-in"))
  var load = PageLoad(address: first.absoluteString)
  #expect(!load.canPin(first.absoluteString, displayed: first))
  _ = load.completed(address: first.absoluteString, title: "Work")
  #expect(load.canPin(first.absoluteString, displayed: first))
  #expect(!load.canPin(first.absoluteString, displayed: next))
  load.begin(next.absoluteString)
  #expect(!load.canPin(first.absoluteString, displayed: first))
  #expect(!load.canPin(next.absoluteString, displayed: next))
  _ = load.completed(address: next.absoluteString, title: "Login")
  #expect(!load.canPin(first.absoluteString, displayed: next))
  #expect(load.canPin(next.absoluteString, displayed: next))
}

@Test func provisionalURLAndTitleObservationsNeverPublishAnUncommittedRedirect() throws {
  let first = "https://work.example/home"
  let destination = "https://login.example/final"
  var load = PageLoad(address: first)
  #expect(load.observed(address: first, title: "Not ready") == nil)
  _ = load.completed(address: first, title: "Work")
  load.begin("https://work.example/forward")
  #expect(load.observed(address: first, title: "Previous") == nil)
  #expect(load.observed(address: destination, title: "Loading") == nil)
  #expect(
    load.completed(address: destination, title: "") == .changed(address: destination, title: ""))
  #expect(
    load.observed(address: destination, title: "Login")
      == .changed(address: destination, title: "Login"))
}

@Test @MainActor func thePinCommandWaitsForTheMaterializedTabsActualPage() async throws {
  let session = UUID()
  let env = try BrowserEnvironment(sessionID: session.uuidString)
  defer { try? FileManager.default.removeItem(at: env.root) }
  let original = "http://127.0.0.1/home"
  let destination = "http://127.0.0.1:8080/account"
  var load = PageLoad(address: original)
  let displayed = URL(string: destination)
  let browser = BrowserRuntime(
    environment: env, canPin: { load.canPin($0.address, displayed: displayed) },
    present: { _, _, _ in })
  try browser.start(waitingForActivation: true)
  defer { browser.stop() }
  try browser.execute(["browser.window.activate", "Docs"])
  try browser.execute(["browser.tab.open", "Docs", original])
  let before = try #require(browser.session)
  let pool = PagePool(makeStore: { $0 }, makePage: { request, _ in request })
  let request = try #require(pool.page(for: before.windows[0]))
  let line = try Wire.encode([
    "jsonrpc": "2.0", "id": 1, "method": "browser.tab.pin",
    "params": ["window": "Docs", "tab": "current", "scope": "window"],
  ])
  let response = try await Task.detached {
    try Endpoint.browser.call(line, session: session)
  }.value
  let error = try #require(try Wire.decode(response)["error"] as? Message)
  #expect((error["message"] as? String)?.contains("load") == true)
  #expect(browser.session == before)
  #expect(try BrowserStore(file: env.database).session == before)
  let event = load.completed(address: destination, title: "")
  let change = try #require(event)
  let pin = ["browser.tab.pin", "Docs", "current", "window"]
  do {
    try browser.execute(pin)
    Issue.record("The stored address still belongs to the previous document")
  } catch let error as PinPageNotReady {
    let notice = BrowserScene.message(for: error, command: .pin)
    #expect(notice.contains("geladen"))
    #expect(!notice.contains(destination))
  }
  try browser.receive(change, from: request)
  try browser.execute(pin)
  #expect(browser.session?.windows[0].selectedTab?.pin?.start == destination)
}
