import Foundation
import HyprBrowserApp
import HyprBrowserKit
import HyprIPC
import HyprT3
import Testing

private let open = ["browser.t3.open", "Docs", "tab", "t3-thread://v2/env/abc"]
private let connect = ["browser.t3.connect", "Docs", "https://t3.example/mcp"]
private let status = ["browser.t3.status", "Docs"]

@MainActor func withRuntime(
  discoverT3: @escaping BrowserRuntime.DiscoverT3 = { testDesktop },
  _ run: (BrowserRuntime, TestT3Client) async throws -> Void
)
  async throws
{
  let env = try BrowserEnvironment(sessionID: UUID().uuidString)
  defer { try? FileManager.default.removeItem(at: env.root) }
  let client = TestT3Client()
  let runtime = BrowserRuntime(
    environment: env, makeT3Client: { _, _ in client }, discoverT3: discoverT3,
    present: { _, _, _ in })
  try runtime.start(waitingForActivation: true)
  defer { runtime.stop() }
  try runtime.execute(["browser.window.activate", "Docs"])
  try runtime.execute(open)
  try await run(runtime, client)
}

@Test @MainActor func t3ConnectionIsExplicitAndBoundToTheProfile() async throws {
  try await withRuntime { runtime, _ in
    #expect(try runtime.execute(status)["connected"] as? Bool == false)
    #expect(try runtime.execute(connect)["accepted"] as? Bool == true)
    #expect(try runtime.execute(status)["busy"] as? Bool == true)
    try await waitForT3(runtime)
    #expect(try runtime.execute(status)["connected"] as? Bool == true)
    try runtime.execute(["browser.workspace.create", "private"])
    try runtime.execute(["browser.workspace.switch", "Docs", "private"])
    try runtime.execute(open)
    #expect(try runtime.execute(status)["connected"] as? Bool == false)
  }
}

@MainActor func waitForT3(_ runtime: BrowserRuntime) async throws {
  let deadline = ContinuousClock.now + .seconds(2)
  while try runtime.execute(status)["busy"] as? Bool == true {
    try #require(ContinuousClock.now < deadline)
    await Task.yield()
  }
}

@Test @MainActor func t3DisconnectWorksFromAWebPageAfterClosingTheLastThread() async throws {
  try await withRuntime { runtime, client in
    try runtime.execute(connect)
    try await waitForT3(runtime)
    let thread = try #require(runtime.session?.windows.first?.selection)
    try runtime.execute(["browser.tab.open", "Docs", "example.org"])
    try runtime.execute(["browser.tab.close", "Docs", thread.uuidString])
    let before = try #require(runtime.session)
    #expect(before.windows.first?.tabs.map(\.address) == ["https://example.org"])
    #expect(await client.disconnections == 0)
    try runtime.execute(["browser.t3.disconnect", "Docs"])
    let deadline = ContinuousClock.now + .seconds(2)
    while await client.disconnections == 0 {
      try #require(ContinuousClock.now < deadline)
      await Task.yield()
    }
    #expect(await client.disconnections == 1)
    #expect(runtime.session == before)
    try runtime.execute(open)
    #expect(try runtime.execute(status)["connected"] as? Bool == false)
  }
}

@Test @MainActor func t3StatusOutsideAThreadOnlyReportsTheActiveConnection() async throws {
  try await withRuntime { runtime, _ in
    try runtime.execute(connect)
    try await waitForT3(runtime)
    try runtime.execute(["browser.t3.refresh", "Docs"])
    try await waitForT3(runtime)
    try runtime.execute(["browser.tab.open", "Docs", "example.org"])
    let online = try runtime.execute(status)
    #expect(Set(online.keys) == ["connected", "busy", "canResume"])
    #expect(online["connected"] as? Bool == true)
    try runtime.execute(["browser.workspace.create", "private"])
    try runtime.execute(["browser.workspace.switch", "Docs", "private"])
    #expect(try runtime.execute(status)["connected"] as? Bool == false)
    try runtime.execute(["browser.t3.disconnect", "Docs"])
    try runtime.execute(["browser.workspace.switch", "Docs", "default"])
    #expect(try runtime.execute(status)["connected"] as? Bool == true)
  }
}

@Test @MainActor func t3HistoryIsReadOnlyOnRequestAndNeverAppearsInStatus() async throws {
  try await withRuntime { runtime, _ in
    try runtime.execute(connect)
    try await waitForT3(runtime)
    #expect(try runtime.execute(status)["loaded"] as? Bool == false)
    try runtime.execute(["browser.t3.refresh", "Docs"])
    try await waitForT3(runtime)
    let result = try runtime.execute(status)
    #expect(result["loaded"] as? Bool == true)
    #expect(result["state"] as? String == "waiting")
    #expect(try !Wire.encode(result).contains("Confidential"))
    #expect(try !Wire.encode(runtime.execute(["browser.status"])).contains("Private"))
  }
}

@Test @MainActor func t3PendingSendCapturesTheExactTabAndNeverRetries() async throws {
  try await withRuntime { runtime, client in
    try runtime.execute(connect)
    try await waitForT3(runtime)
    try runtime.execute(["browser.t3.refresh", "Docs"])
    try await waitForT3(runtime)
    let tab = try #require(runtime.session?.windows.first?.selection)
    let send = ["browser.t3.send", "Docs", tab.uuidString, "One message"]
    let result = try runtime.execute(send)
    #expect(result["accepted"] as? Bool == true)
    #expect(result["sent"] == nil)
    let request = try #require(result["requestID"] as? String)
    #expect(try runtime.execute(status)["requestID"] as? String == request)
    #expect(throws: CommandError.self) { try runtime.execute(send) }
    try runtime.execute(["browser.workspace.create", "private"])
    try runtime.execute(["browser.workspace.switch", "Docs", "private"])
    try runtime.execute(open)
    #expect(throws: CommandError.self) { try runtime.execute(send) }
    #expect(try runtime.execute(status)["delivery"] == nil)
    await Task.yield()
    try runtime.execute(["browser.workspace.switch", "Docs", "default"])
    try await waitForT3(runtime)
    #expect(try runtime.execute(status)["delivery"] as? String == "sent")
    let receipt = try runtime.execute(["browser.t3.receipt", "Docs", request])
    #expect(receipt["state"] as? String == "sent")
    #expect(throws: CommandError.self) {
      try runtime.execute(["browser.t3.receipt", "Docs", UUID().uuidString])
    }
    #expect(await client.requests.map(\.uuidString) == [request])
    #expect(await client.sent == [T3ThreadID(environmentID: "env", threadID: "abc")])
  }
}

@Test(arguments: [true, false]) @MainActor
func t3ReadOnlyThreadsAndMissingGrantsDenyWrites(_ readOnly: Bool) async throws {
  try await withRuntime { runtime, client in
    await client.restrictAccess(readOnly: readOnly)
    try runtime.execute(connect)
    try await waitForT3(runtime)
    try runtime.execute(["browser.t3.refresh", "Docs"])
    try await waitForT3(runtime)
    let tab = try #require(runtime.session?.windows.first?.selection)
    #expect(try runtime.execute(status)["canSend"] as? Bool == false)
    #expect(throws: CommandError.self) {
      try runtime.execute(["browser.t3.send", "Docs", tab.uuidString, "No"])
    }
    try await waitForT3(runtime)
    #expect(await client.sent.isEmpty)
  }
}

private func handle(_ result: Message, _ field: String) throws -> String {
  let rows = try #require(result[field] as? [Message])
  return try #require(rows.first?["key"] as? String)
}

@Test @MainActor func t3ProjectSelectionUsesOpaqueKeysAndBindsLocalThreadsToTheirEndpoint()
  async throws
{
  try await withRuntime { runtime, _ in
    try runtime.execute(connect)
    try await waitForT3(runtime)
    let catalog = ["browser.t3.catalog", "Docs"]
    try runtime.execute(["browser.t3.projects", "Docs", "first"])
    try await waitForT3(runtime)
    let project = try handle(runtime.execute(catalog), "projects")
    try runtime.execute(["browser.t3.threads", "Docs", project, "first"])
    try await waitForT3(runtime)
    let thread = try handle(runtime.execute(catalog), "threads")
    let choose = ["browser.t3.choose", "Docs", "tab", thread]
    try runtime.execute(choose)
    #expect(runtime.session?.windows[0].tabs.count == 2)
    try runtime.execute(["browser.t3.disconnect", "Docs"])
    try runtime.execute(["browser.t3.connect", "Docs", "https://other.example/mcp"])
    try await waitForT3(runtime)
    #expect(throws: CommandError.self) { try runtime.execute(["browser.t3.refresh", "Docs"]) }
    #expect(throws: CommandError.self) { try runtime.execute(choose) }
  }
}

@Test @MainActor func t3LaunchProducesOneSelectableThreadWithoutChangingTheActiveView() async throws
{
  try await withRuntime { runtime, _ in
    try runtime.execute(connect)
    try await waitForT3(runtime)
    let catalog = ["browser.t3.catalog", "Docs"]
    try runtime.execute(["browser.t3.projects", "Docs", "first"])
    try await waitForT3(runtime)
    let project = try handle(runtime.execute(catalog), "projects")
    let before = runtime.session
    let launch = ["browser.t3.launch", "Docs", project, "Start"]
    let response = try runtime.execute(launch)
    let id = try #require(response["requestID"] as? String)
    #expect(try runtime.execute(status)["requestID"] as? String == id)
    #expect(throws: CommandError.self) { try runtime.execute(launch) }
    try await waitForT3(runtime)
    #expect(runtime.session == before)
    let key = try #require(try runtime.execute(catalog)["launched"] as? String)
    try runtime.execute(["browser.t3.choose", "Docs", "tab", key])
    let tab = try #require(runtime.session?.windows.first?.tabs.last)
    #expect(tab.content == .t3(.init(environmentID: nil, threadID: "new")))
    #expect(tab.endpoint?.absoluteString == "https://t3.example/mcp")
  }
}

@Test @MainActor func t3EarlierHistoryExtendsTheSameViewUntilExhausted() async throws {
  try await withRuntime { runtime, _ in
    try runtime.execute(connect)
    try await waitForT3(runtime)
    try runtime.execute(["browser.t3.refresh", "Docs"])
    try await waitForT3(runtime)
    let earlier = ["browser.t3.earlier", "Docs"]
    try runtime.execute(earlier)
    try await waitForT3(runtime)
    #expect(try runtime.execute(status)["messageCount"] as? Int == 2)
    #expect(throws: CommandError.self) { try runtime.execute(earlier) }
  }
}

@Test @MainActor func t3ForeignWindowPinRequiresExplicitReturnToOwnerBeforeAccess() async throws {
  try await withRuntime { runtime, _ in
    try runtime.execute(["browser.tab.pin", "Docs", "current", "window"])
    let pin = try #require(runtime.session?.windows.first?.selection)
    try runtime.execute(["browser.workspace.create", "private"])
    try runtime.execute(["browser.workspace.switch", "Docs", "private"])
    try runtime.execute(["browser.tab.select", "Docs", pin.uuidString])
    #expect(throws: CommandError.self) { try runtime.execute(connect) }
    try runtime.execute(["browser.t3.origin", "Docs"])
    #expect(runtime.session?.windows.first?.workspace == runtime.session?.workspaces.first?.id)
    #expect(runtime.session?.windows.first?.selection == pin)
    #expect(try runtime.execute(status)["connected"] as? Bool == false)
  }
}

@Test @MainActor func t3LostDeliveryKeepsReadsAvailableAndRequiresTheSameUUIDToUnlock() async throws
{
  try await withRuntime { runtime, client in
    try runtime.execute(connect)
    try await waitForT3(runtime)
    try runtime.execute(["browser.t3.refresh", "Docs"])
    try await waitForT3(runtime)
    let tab = try #require(runtime.session?.windows.first?.selection)
    let send = ["browser.t3.send", "Docs", tab.uuidString, "Secret"]
    await client.dropReceipts()
    let id = try #require(try runtime.execute(send)["requestID"] as? String)
    try await waitForT3(runtime)
    try runtime.execute(["browser.t3.refresh", "Docs"])
    try await waitForT3(runtime)
    let receipt = try runtime.execute(["browser.t3.receipt", "Docs", id])
    #expect(receipt["state"] as? String == "unconfirmed")
    #expect(try !Wire.encode(receipt).contains("Secret"))
    #expect(throws: CommandError.self) {
      try runtime.execute(["browser.t3.reviewed", "Docs", UUID().uuidString])
    }
    #expect(throws: CommandError.self) { try runtime.execute(send) }
    try runtime.execute(["browser.t3.reviewed", "Docs", id])
    #expect(await client.requests.map(\.uuidString) == [id])
    #expect(try runtime.execute(status)["canSend"] as? Bool == true)
  }
}

@Test @MainActor func t3LaunchLookupUsesTheOriginalRequestWithoutLaunchingTwice() async throws {
  try await withRuntime { runtime, client in
    try runtime.execute(connect)
    try await waitForT3(runtime)
    let catalog = ["browser.t3.catalog", "Docs"]
    try runtime.execute(["browser.t3.projects", "Docs", "first"])
    try await waitForT3(runtime)
    let key = try handle(runtime.execute(catalog), "projects")
    let launch = ["browser.t3.launch", "Docs", key, "Start"]
    await client.dropReceipts()
    let id = try #require(try runtime.execute(launch)["requestID"] as? String)
    try await waitForT3(runtime)
    #expect(throws: CommandError.self) { try runtime.execute(launch) }
    try runtime.execute(["browser.t3.lookup", "Docs", id])
    try await waitForT3(runtime)
    let receipt = try runtime.execute(["browser.t3.receipt", "Docs", id])
    #expect(receipt["state"] as? String == "launched")
    #expect(await client.lookups.map(\.uuidString) == [id])
    #expect(await client.requests.map(\.uuidString) == [id])
    let launched = try #require(try runtime.execute(catalog)["launched"] as? String)
    try runtime.execute(["browser.t3.choose", "Docs", "tab", launched])
    let tab = try #require(runtime.session?.windows[0].selectedTab)
    #expect(tab.content == .t3(.init(environmentID: nil, threadID: "recovered")))
  }
}

@Test @MainActor func t3ConnectWithoutANativeTabOnlyAuthorizesTheActiveProfile() async throws {
  try await withRuntime { runtime, client in
    try runtime.execute(["browser.tab.open", "Docs", "example.org"])
    let before = runtime.session
    try runtime.execute(connect)
    try await waitForT3(runtime)
    #expect(await client.connections == 1)
    #expect(try runtime.execute(status)["connected"] as? Bool == true)
    #expect(runtime.session == before)
  }
}

@Test @MainActor func offlineThreadSearchNeedsNoTabAndNeverConnects() async throws {
  try await withRuntime { runtime, client in
    try runtime.execute(["browser.workspace.create", "empty"])
    try runtime.execute(["browser.workspace.switch", "Docs", "empty"])
    let before = runtime.session
    let response = try await runtime.perform(["browser.t3.search", "Docs", "@t3"])
    #expect(response["state"] as? String == "offline")
    #expect(response["reason"] as? String == "signInRequired")
    #expect(response["endpoint"] as? String == "http://127.0.0.1:62134/mcp")
    #expect((response["threads"] as? [Message])?.isEmpty == true)
    #expect(runtime.session == before)
    #expect(await client.connections == 0)
  }
}

@MainActor @Test func browserUpdateCommandsDoNotNavigateOrCreateWindows() async throws {
  try await withRuntime { runtime, _ in
    let before = runtime.session
    let status = try runtime.execute(["browser.update.status"])
    #expect(status["available"] as? Bool == false)
    #expect(runtime.session == before)
  }
}
