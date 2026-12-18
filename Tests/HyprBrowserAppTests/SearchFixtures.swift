import HyprIPC
import HyprT3
import Testing

@testable import HyprBrowserApp

actor DesktopFixture {
  private var current = testDesktop

  func replace(with desktop: T3Desktop?) { current = desktop }
  func discover() async -> T3Desktop? { current }
}

let connectForSearch = ["browser.t3.connect", "Docs", "http://127.0.0.1:62134/mcp"]
let searchThreads = ["browser.t3.search", "Docs"]

@MainActor func waitForDesktop(_ scene: BrowserScene) async throws {
  let deadline = ContinuousClock.now + .seconds(2)
  while scene.location?.checkingDesktop == true {
    try #require(ContinuousClock.now < deadline)
    await Task.yield()
  }
}

@MainActor func searchResponse(_ runtime: BrowserRuntime, _ query: String = "@t3") async throws
  -> Message
{
  let deadline = ContinuousClock.now + .seconds(2)
  while true {
    let response = try await runtime.perform(searchThreads + [query])
    guard response["state"] as? String == "loading" else { return response }
    try #require(ContinuousClock.now < deadline)
    await Task.yield()
  }
}

@MainActor func results(_ runtime: BrowserRuntime, _ query: String) async throws -> [Message] {
  let response = try await searchResponse(runtime, query)
  try #require(response["state"] as? String == "ready")
  return try #require(response["threads"] as? [Message])
}
