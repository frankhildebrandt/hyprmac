import Foundation
import HyprBrowserKit
import HyprIPC
import HyprT3
import Testing

@testable import HyprBrowserApp

@Test @MainActor func threadSearchLoadsOnceAcrossEmptyPagesAndFiltersLocally() async throws {
  try await withRuntime { runtime, client in
    try await runtime.perform(connectForSearch)
    try await waitForT3(runtime)
    let before = runtime.session
    let matches = try await results(runtime, "wORK")
    #expect(matches.count == 6)
    let summary = try await runtime.perform(searchThreads + ["@t3 nonexistent"])
    #expect(summary["partial"] as? Bool == true)
    let first = try #require(matches.first)
    #expect(Set(first.keys) == ["key", "project", "title"])
    #expect(first["project"] as? String == "Work")
    #expect(first["title"] as? String == "Design 1")
    let recent = try await results(runtime, "@t3")
    #expect(first["key"] as? String == recent.first?["key"] as? String)
    #expect(try await results(runtime, "@t3 design 7").count == 1)
    #expect(try await results(runtime, "Confidential").isEmpty)
    #expect(await client.summaryCursors == [nil, 100])
    #expect(runtime.session == before)
    #expect(try !Wire.encode(runtime.execute(["browser.status"])).contains("Design"))
  }
}

@Test @MainActor func threadSearchKeysOpenOnlyInTheConnectionThatReturnedThem() async throws {
  try await withRuntime { runtime, _ in
    try await runtime.perform(connectForSearch)
    try await waitForT3(runtime)
    let matches = try await results(runtime, "design 2")
    let key = try #require(matches.first?["key"] as? String)
    let open = ["browser.t3.open_web", "Docs", "current", key]
    try await runtime.perform(open)
    let window = try #require(runtime.session?.windows.first)
    #expect(
      window.tabs.map(\.address) == ["t3-thread://v2/env/abc", "http://127.0.0.1:62134/env/task-2"])
    try runtime.execute(["browser.workspace.create", "other"])
    try runtime.execute(["browser.workspace.switch", "Docs", "other"])
    await #expect(throws: CommandError.self) { _ = try await runtime.perform(open) }
    try runtime.execute(["browser.workspace.switch", "Docs", "default"])
    try runtime.execute(["browser.t3.disconnect", "Docs"])
    try runtime.execute(["browser.t3.connect", "Docs", "https://other.example/mcp"])
    try await waitForT3(runtime)
    #expect(try await runtime.perform(searchThreads + ["@t3"])["state"] as? String == "offline")
    await #expect(throws: CommandError.self) { _ = try await runtime.perform(open) }
  }
}

@Test @MainActor func resumingT3InvalidatesPreviousSuggestionsEvenOnTheSameEndpoint() async throws {
  try await withRuntime { runtime, client in
    try await runtime.perform(connectForSearch)
    try await waitForT3(runtime)
    let matches = try await results(runtime, "@t3")
    let key = try #require(matches.first?["key"] as? String)
    await client.expireSession(resumable: true)
    try runtime.execute(["browser.t3.refresh", "Docs"])
    try await waitForT3(runtime)
    try await runtime.perform(connectForSearch)
    try await waitForT3(runtime)
    await #expect(throws: CommandError.self) {
      _ = try await runtime.perform(["browser.t3.open_web", "Docs", "new", key])
    }
  }
}

@Test @MainActor func threadSearchSessionLossRequiresExplicitReconnect() async throws {
  try await withRuntime { runtime, client in
    try await runtime.perform(connectForSearch)
    try await waitForT3(runtime)
    await client.expireSession(resumable: true)
    _ = try await searchResponse(runtime)
    try await waitForT3(runtime)
    let status = try runtime.execute(["browser.t3.status", "Docs"])
    #expect(status["connected"] as? Bool == false)
    #expect(status["canResume"] as? Bool == true)
    #expect(await client.connections == 1)
  }
}

@Test @MainActor func threadPrefixDefaultsToTheFirstMatchAndCyclesOnlyThroughThreads() async throws
{
  try await withRuntime { runtime, _ in
    try await runtime.perform(connectForSearch)
    try await waitForT3(runtime)
    let matches = try await results(runtime, "@t3")
    let window = try #require(runtime.session?.windows.first)
    var calls: [[String]] = []
    let scene = BrowserScene(
      window: window, settings: BrowserSettings(),
      profiles: try #require(runtime.session?.workspaces)
    ) { calls.append($0) }
    scene.connections = runtime.connections
    for step in [0, 1, -1] {
      scene.showLocation(.new)
      scene.location?.input = "@t3"
      try await waitForDesktop(scene)
      if step != 0 { scene.moveLocation(by: step) }
      scene.submitLocation()
      let key = try #require(matches[step < 0 ? 5 : step]["key"] as? String)
      #expect(calls.last == ["browser.t3.open_web", window.id.uuidString, "new", key])
    }
  }
}

@Test @MainActor func openingLocationLoadsThreadsAlongsideTabsWithoutChangingDefaultSearch()
  async throws
{
  try await withRuntime { runtime, client in
    try runtime.execute(["browser.tab.open", "Docs", "design.example"])
    try await runtime.perform(connectForSearch)
    try await waitForT3(runtime)
    let session = try #require(runtime.session)
    let window = session.windows[0]
    var calls: [[String]] = []
    let scene = BrowserScene(
      window: window, settings: BrowserSettings(), profiles: session.workspaces
    ) { calls.append($0) }
    scene.connections = runtime.connections
    scene.showLocation(.current)
    scene.location?.input = "design"
    let deadline = ContinuousClock.now + .seconds(2)
    while scene.threadMatches.isEmpty {
      try #require(ContinuousClock.now < deadline)
      await Task.yield()
    }
    #expect(scene.locationMatches.count == 1)
    #expect(scene.threadMatches.count == 6)
    scene.submitLocation()
    #expect(calls == [["browser.location.open", window.id.uuidString, "current", "design"]])
    scene.showLocation(.new)
    scene.location?.input = "design"
    try await waitForDesktop(scene)
    scene.moveLocation(by: 1)
    scene.moveLocation(by: 1)
    scene.submitLocation()
    #expect(calls.last?.first == "browser.t3.open_web")
    #expect(await client.summaryCursors == [nil, 100])
  }
}

@Test @MainActor func expiredSelectionRequiresFreshInputOrAnExplicitArrowBeforeOpening()
  async throws
{
  try await withRuntime { runtime, _ in
    try await runtime.perform(connectForSearch)
    try await waitForT3(runtime)
    _ = try await results(runtime, "@t3")
    let session = try #require(runtime.session)
    var calls: [[String]] = []
    let scene = BrowserScene(
      window: session.windows[0], settings: BrowserSettings(), profiles: session.workspaces
    ) { calls.append($0) }
    scene.connections = runtime.connections
    scene.showLocation(.new)
    scene.location?.input = "@t3"
    try await waitForDesktop(scene)
    scene.moveLocation(by: 1)
    try runtime.execute(["browser.t3.disconnect", "Docs"])
    #expect(scene.threadMatches.isEmpty)
    scene.update(
      window: session.windows[0], settings: BrowserSettings(), profiles: session.workspaces)
    #expect(scene.location?.input == "@t3")
    scene.submitLocation()
    try await runtime.perform(connectForSearch)
    try await waitForT3(runtime)
    let matches = try await results(runtime, "@t3")
    scene.submitLocation()
    #expect(calls.isEmpty)
    scene.moveLocation(by: 1)
    scene.submitLocation()
    let key = try #require(matches.first?["key"] as? String)
    #expect(calls.first?.last == key)
  }
}
