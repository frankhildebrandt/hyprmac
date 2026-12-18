import Foundation
import HyprBrowserKit
import HyprT3
import Testing

@testable import HyprBrowserApp

@Test @MainActor func aThreadQueryOffersTheLocalEndpointWithoutStartingSignIn() async throws {
  try await withRuntime { runtime, client in
    let session = try #require(runtime.session)
    let scene = BrowserScene(
      window: session.windows[0], settings: BrowserSettings(), profiles: session.workspaces
    ) { _ in Issue.record("Typing or pressing Return must not start authentication") }
    scene.connections = runtime.connections
    scene.showLocation(.new)
    scene.location?.input = "@t3"
    try await waitForDesktop(scene)
    #expect(scene.location?.desktop?.endpoint.absoluteString == "http://127.0.0.1:62134/mcp")
    scene.submitLocation()
    #expect(scene.location?.input == "@t3")
    #expect(await client.connections == 0)
    scene.showLocation(nil)
    #expect(scene.location == nil)
  }
}

@Test @MainActor func threadSearchSignInRequiresAnExplicitActionInTheOriginalDraft() async throws {
  try await withRuntime { runtime, _ in
    var session = try #require(runtime.session)
    let id = session.windows[0].id
    try session.createWorkspace("other")
    var calls: [[String]] = []
    let scene = BrowserScene(
      window: try session.window(id), settings: BrowserSettings(), profiles: session.workspaces
    ) { calls.append($0) }
    scene.connections = runtime.connections
    scene.showLocation(.new)
    scene.location?.input = "@t3"
    try await waitForDesktop(scene)
    let entry = try #require(scene.location)
    await scene.connectForSearch(from: entry.id)
    try session.switchWorkspace("other", in: id)
    try scene.update(
      window: session.window(id), settings: BrowserSettings(), profiles: session.workspaces)
    scene.showLocation(.new)
    scene.location?.input = "@t3"
    try await waitForDesktop(scene)
    await scene.connectForSearch(from: entry.id)
    #expect(calls == [["browser.t3.connect", id.uuidString, "http://127.0.0.1:62134/mcp"]])
  }
}

@Test @MainActor func aDesktopChangeRequiresANewClickForSearchAuthorization() async throws {
  let running = DesktopFixture()
  try await withRuntime(discoverT3: running.discover) { runtime, _ in
    let session = try #require(runtime.session)
    var calls: [T3Desktop?] = []
    let scene = BrowserScene(
      window: session.windows[0], settings: BrowserSettings(), profiles: session.workspaces
    ) { _, desktop in calls.append(desktop) }
    scene.connections = runtime.connections
    scene.showLocation(.new)
    scene.location?.input = "@t3"
    try await waitForDesktop(scene)
    let id = try #require(scene.location?.id)
    let next = T3Desktop(origin: "http://127.0.0.1:62135", environmentID: "env", pid: 222)
    await running.replace(with: next)
    await scene.connectForSearch(from: id)
    #expect(calls.isEmpty)
    #expect(scene.location?.desktop == next)
    await scene.connectForSearch(from: id)
    #expect(calls == [next])
  }
}
