import Foundation
import HyprBrowserKit
import HyprIPC
import HyprT3
import Testing

@testable import HyprBrowserApp

let testDesktop = T3Desktop(origin: "http://127.0.0.1:62134", environmentID: "env", pid: 123)

private actor DelayedDesktop {
  private var result: CheckedContinuation<T3Desktop?, Never>?
  func discover() async -> T3Desktop? {
    if result != nil { return testDesktop }
    return await withCheckedContinuation { result = $0 }
  }
  func waitForProbe() async throws {
    let deadline = ContinuousClock.now + .seconds(2)
    while result == nil {
      try #require(ContinuousClock.now < deadline)
      await Task.yield()
    }
  }
  func finish() { result?.resume(returning: testDesktop) }
}

@Test @MainActor func onlyTheMostRecentWebCommandCanNavigate() async throws {
  let environment = try BrowserEnvironment(sessionID: UUID().uuidString)
  defer { try? FileManager.default.removeItem(at: environment.root) }
  let probe = DelayedDesktop()
  let runtime = BrowserRuntime(environment: environment, discoverT3: probe.discover) { _, _, _ in }
  try runtime.start(waitingForActivation: true)
  defer { runtime.stop() }
  try runtime.execute(["browser.window.activate", "Docs"])
  let open = ["browser.t3.open_web", "Docs", "current"]
  let first = Task { @MainActor in
    try await runtime.perform(open + ["t3-thread://v2/env/one"])
    return true
  }
  try await probe.waitForProbe()
  try await runtime.perform(open + ["https://app.t3.codes/threads/env/two"])
  await probe.finish()
  await #expect(throws: SupersededDesktopRequest.self) { try await first.value }
  #expect(runtime.session?.windows[0].tabs.map(\.address) == ["http://127.0.0.1:62134/env/two"])
}

@Test @MainActor func typingANewAddressCancelsAnUnfinishedDesktopLookup() async throws {
  let probe = DelayedDesktop()
  try await withRuntime(discoverT3: probe.discover) { runtime, _ in
    try runtime.execute(["browser.tab.open", "Docs", "example.org"])
    let before = try #require(runtime.session)
    let scene = BrowserScene(
      window: before.windows[0], settings: BrowserSettings(), profiles: before.workspaces
    ) { _ in Issue.record("Typing must not submit another command") }
    scene.connections = runtime.connections
    let pending = Task { @MainActor in
      try await runtime.perform([
        "browser.t3.open_web", "Docs", "current", "t3-thread://v2/env/abc",
      ])
      return true
    }
    try await probe.waitForProbe()
    scene.editing = true
    scene.address = "example.net"
    await probe.finish()
    await #expect(throws: SupersededDesktopRequest.self) { try await pending.value }
    #expect(runtime.session == before)
  }
}

@Test(
  .serialized,
  arguments: [
    [["browser.tab.open", "Docs", "example.net"]],
    [["browser.navigate", "Docs", "example.net"]],
    [["browser.tab.pin", "Docs", "current", "workspace"]],
    [["browser.location.show", "Docs", "new"]],
    [["browser.window.close", "Docs"], ["browser.window.activate", "Docs"]],
    [
      ["browser.workspace.switch", "Docs", "other"],
      ["browser.workspace.switch", "Docs", "default"],
    ],
    [["browser.tab.open", "Docs", "example.net"], ["browser.tab.previous", "Docs"]],
  ])
@MainActor func aLateOpenCannotReplaceANewerSelection(_ changes: [[String]]) async throws {
  let session = UUID()
  let environment = try BrowserEnvironment(sessionID: session.uuidString)
  defer { try? FileManager.default.removeItem(at: environment.root) }
  let probe = DelayedDesktop()
  let runtime = BrowserRuntime(environment: environment, discoverT3: probe.discover) { _, _, _ in }
  try runtime.start(waitingForActivation: true)
  defer { runtime.stop() }
  try runtime.execute(["browser.window.activate", "Docs"])
  try runtime.execute(["browser.tab.open", "Docs", "example.org"])
  try runtime.execute(["browser.workspace.create", "other"])
  let request = try Wire.encode([
    "jsonrpc": "2.0", "id": 29, "method": "browser.t3.open_web",
    "params": ["window": "Docs", "destination": "current", "input": "t3-thread://v2/env/task"],
  ])
  async let reply = browserSocketReply(request, session: session)
  try await probe.waitForProbe()
  for change in changes { try runtime.execute(change) }
  let before = runtime.session
  await probe.finish()
  let response = try await Wire.decode(reply)
  #expect(response["id"] as? Int == 29)
  #expect(response["result"] == nil)
  let error = try #require(response["error"] as? Message)
  #expect(error["code"] as? Int == -32000)
  #expect(error["message"] as? String == "T3 target changed during discovery")
  #expect(runtime.session == before)
}

@Test(arguments: ["current", "new"])
@MainActor func pageRedirectDuringDiscoveryProtectsOnlyTheCurrentTab(_ destination: String)
  async throws
{
  let probe = DelayedDesktop()
  try await withRuntime(discoverT3: probe.discover) { runtime, _ in
    try runtime.execute(["browser.tab.open", "Docs", "example.org"])
    let window = try #require(runtime.session?.windows.first)
    let pool = PagePool(makeStore: { $0 }, makePage: { request, _ in request })
    let request = try #require(pool.page(for: window))
    let pending = Task { @MainActor in
      try await runtime.perform([
        "browser.t3.open_web", "Docs", destination, "t3-thread://v2/env/task",
      ])
      return true
    }
    try await probe.waitForProbe()
    let redirect = "https://example.org/account"
    try runtime.receive(.changed(address: redirect, title: "Account"), from: request)
    await probe.finish()
    if destination == "current" {
      await #expect(throws: SupersededDesktopRequest.self) { try await pending.value }
      #expect(runtime.session?.windows.first?.selectedTab?.address == redirect)
    } else {
      _ = try await pending.value
      let updated = try #require(runtime.session?.windows.first)
      #expect(updated.tabs.first(where: { $0.id == request.tab })?.address == redirect)
      #expect(updated.selectedTab?.address == "http://127.0.0.1:62134/env/task")
    }
  }
}

@Test @MainActor func browserSocketRepliesWithTheCommittedLocalTab() async throws {
  let session = UUID()
  let environment = try BrowserEnvironment(sessionID: session.uuidString)
  defer { try? FileManager.default.removeItem(at: environment.root) }
  let runtime = BrowserRuntime(
    environment: environment, discoverT3: { testDesktop }, present: { _, _, _ in })
  try runtime.start(waitingForActivation: true)
  defer { runtime.stop() }
  try runtime.execute(["browser.window.activate", "Docs"])
  let request = try Wire.encode([
    "jsonrpc": "2.0", "id": 29, "method": "browser.t3.open_web",
    "params": ["window": "Docs", "destination": "new", "input": "t3-thread://v2/env/task:123"],
  ])
  let reply = try await browserSocketReply(request, session: session)
  let response = try Wire.decode(reply)
  #expect(response["id"] as? Int == 29)
  try #require(response["error"] == nil)
  let result = try #require(response["result"] as? Message)
  let tab = try #require(runtime.session?.windows.first?.selectedTab)
  #expect(result["tab"] as? String == tab.id.uuidString)
  #expect(tab.address == "http://127.0.0.1:62134/env/task%3A123")
}
