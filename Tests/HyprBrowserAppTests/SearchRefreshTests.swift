import Foundation
import HyprBrowserKit
import HyprIPC
import HyprT3
import Testing

@testable import HyprBrowserApp

@MainActor private func waitForIndex(_ search: T3Search) async throws {
  let deadline = ContinuousClock.now + .seconds(2)
  while search.loading {
    try #require(ContinuousClock.now < deadline)
    await Task.yield()
  }
}

@Test @MainActor func theSameThreadStaysSelectedAcrossARefresh() async throws {
  try await withRuntime { runtime, client in
    try await runtime.perform(connectForSearch)
    try await waitForT3(runtime)
    let session = try #require(runtime.session)
    let window = session.windows[0]
    var actions: [[String]] = []
    let scene = BrowserScene(
      window: window, settings: BrowserSettings(), profiles: session.workspaces
    ) { actions.append($0) }
    scene.connections = runtime.connections
    let connection = try #require(scene.activeConnection)
    scene.showLocation(.new)
    scene.location?.input = "@t3"
    try await waitForDesktop(scene)
    try await waitForIndex(connection.search)
    scene.moveLocation(by: 1)
    let selected = try #require(scene.selectedLocationID)
    let second = scene.threadMatches[1].thread
    let newTitle = T3ThreadSummary(thread: second, projectID: "work", title: "Revised")
    await client.supplySearchPages([.init(items: [newTitle], nextCursor: nil)])
    connection.refreshSearch(on: try #require(testDesktop), at: .now + .seconds(61))
    let response = try runtime.execute(searchThreads + ["@t3"], desktop: testDesktop)
    #expect(response["state"] as? String == "loading")
    #expect((response["threads"] as? [Message])?.isEmpty == true)
    try await waitForIndex(connection.search)
    #expect(scene.threadMatches.map(\.title) == ["Revised"])
    #expect(scene.threadMatches.map(\.id) == [selected])
    scene.update(window: window, settings: BrowserSettings(), profiles: session.workspaces)
    scene.submitLocation()
    #expect(actions == [["browser.t3.open_web", window.id.uuidString, "new", selected.uuidString]])
    if let action = actions.first {
      try await runtime.perform(action)
      #expect(
        runtime.session?.windows.first?.selectedTab?.address == "http://127.0.0.1:62134/env/task-2")
    }
  }
}

@Test @MainActor func theSearchCanDisconnectOnlyItsOriginalProfileSession() async throws {
  try await withRuntime { runtime, _ in
    try await runtime.perform(connectForSearch)
    try await waitForT3(runtime)
    let session = try #require(runtime.session)
    let window = session.windows[0]
    var actions: [[String]] = []
    let scene = BrowserScene(
      window: window, settings: BrowserSettings(), profiles: session.workspaces
    ) { actions.append($0) }
    scene.connections = runtime.connections
    let original = try #require(scene.activeConnection)
    scene.showLocation(.new)
    scene.location?.input = "@t3"
    let entry = try #require(scene.location)
    scene.disconnectForSearch(original, from: entry.id)
    scene.showLocation(.new)
    scene.location?.input = "@t3"
    scene.disconnectForSearch(original, from: entry.id)
    try runtime.execute(["browser.t3.disconnect", "Docs"])
    try runtime.execute(["browser.t3.connect", "Docs", "https://other.example/mcp"])
    try await waitForT3(runtime)
    let next = try #require(scene.location)
    scene.disconnectForSearch(original, from: next.id)
    #expect(actions == [["browser.t3.disconnect", window.id.uuidString]])
  }
}
