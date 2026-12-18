import Foundation
import HyprBrowserKit
import HyprIPC
import HyprT3
import Testing

@testable import HyprBrowserApp

@Test(arguments: ["https://server.example/mcp", "http://127.0.0.1:62135/mcp"])
@MainActor func localSearchNeverUsesADifferentNativeConnection(_ endpoint: String) async throws {
  try await withRuntime { runtime, client in
    try runtime.execute(["browser.t3.connect", "Docs", endpoint])
    try await waitForT3(runtime)
    let response = try await runtime.perform(searchThreads + ["@t3"])
    #expect(response["state"] as? String == "offline")
    #expect(response["reason"] as? String == "differentEndpoint")
    #expect(response["endpoint"] as? String == "http://127.0.0.1:62134/mcp")
    #expect((response["threads"] as? [Message])?.isEmpty == true)
    #expect(await client.projectCursors.isEmpty)
    #expect(await client.summaryCursors.isEmpty)
    #expect(await client.disconnections == 0)
    #expect(try runtime.execute(["browser.t3.status", "Docs"])["connected"] as? Bool == true)
  }
}

@Test @MainActor func mixedSuggestionsNeverReadFromANativeRemoteSession() async throws {
  try await withRuntime { runtime, client in
    try runtime.execute(["browser.t3.connect", "Docs", "https://server.example/mcp"])
    try await waitForT3(runtime)
    let session = try #require(runtime.session)
    let scene = BrowserScene(
      window: session.windows[0], settings: BrowserSettings(), profiles: session.workspaces
    ) { _ in Issue.record("Opening the bar must not log in or disconnect") }
    scene.connections = runtime.connections
    scene.showLocation(.new)
    scene.location?.input = "design"
    try await waitForDesktop(scene)
    #expect(scene.threadMatches.isEmpty)
    scene.location?.input = "@t3"
    try await waitForDesktop(scene)
    #expect(scene.threadMatches.isEmpty)
    #expect(await client.projectCursors.isEmpty)
    #expect(await client.summaryCursors.isEmpty)
    #expect(await client.connections == 1)
  }
}

@Test(arguments: [
  ("env", Int32(456)), ("other", Int32(123)),
])
@MainActor func aRestartOnTheSamePortCannotInheritSearchKeysOrAuthorization(
  environment: String, pid: Int32
) async throws {
  let running = DesktopFixture()
  try await withRuntime(discoverT3: running.discover) { runtime, client in
    try await runtime.perform(connectForSearch)
    try await waitForT3(runtime)
    let matches = try await results(runtime, "@t3")
    let key = try #require(matches.first?["key"] as? String)
    let before = runtime.session
    await running.replace(
      with: T3Desktop(origin: "http://127.0.0.1:62134", environmentID: environment, pid: pid))
    let response = try await runtime.perform(searchThreads + ["@t3"])
    #expect(response["state"] as? String == "offline")
    #expect((response["threads"] as? [Message])?.isEmpty == true)
    await #expect(throws: CommandError.self) {
      _ = try await runtime.perform(["browser.t3.open_web", "Docs", "new", key])
    }
    #expect(await client.disconnections == 0)
    #expect(runtime.session == before)
  }
}

@Test @MainActor func aMissingDesktopNeverExposesAnOldEndpointOrCachedTitles() async throws {
  let running = DesktopFixture()
  try await withRuntime(discoverT3: running.discover) { runtime, client in
    try await runtime.perform(connectForSearch)
    try await waitForT3(runtime)
    _ = try await results(runtime, "@t3")
    await running.replace(with: nil)
    let response = try await runtime.perform(searchThreads + ["@t3"])
    #expect(response["state"] as? String == "offline")
    #expect(response["reason"] as? String == "desktopUnavailable")
    #expect(response["endpoint"] == nil)
    #expect((response["threads"] as? [Message])?.isEmpty == true)
    #expect(await client.disconnections == 0)
  }
}

@Test @MainActor func aRestartBeforeTheFirstSearchCannotReuseAnOlderGrant() async throws {
  let running = DesktopFixture()
  try await withRuntime(discoverT3: running.discover) { runtime, client in
    try await runtime.perform(connectForSearch)
    try await waitForT3(runtime)
    await running.replace(
      with: T3Desktop(origin: "http://127.0.0.1:62134", environmentID: "other", pid: 456))
    let response = try await runtime.perform(searchThreads + ["@t3"])
    #expect(response["state"] as? String == "offline")
    #expect(response["reason"] as? String == "differentEndpoint")
    #expect(await client.projectCursors.isEmpty)
    #expect(await client.disconnections == 0)
  }
}
