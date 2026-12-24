import Foundation
import HyprBrowserKit
import HyprIPC
import HyprT3
import Testing

@testable import HyprBrowserApp

/// A scene for one window of a session, with default settings.
extension BrowserScene {
  convenience init(
    _ window: UUID, of session: BrowserSession, send: @escaping ([String]) -> Void
  ) throws {
    try self.init(
      window: session.window(window), settings: BrowserSettings(), profiles: session.workspaces,
      send: send)
  }

  func update(_ window: UUID, of session: BrowserSession) throws {
    try update(
      window: session.window(window), settings: BrowserSettings(), profiles: session.workspaces)
  }
}

actor DesktopFixture {
  private var current = testDesktop

  func replace(with desktop: T3Desktop?) { current = desktop }
  func discover() async -> T3Desktop? { current }
}

let connectForSearch = ["browser.t3.connect", "Docs", "http://127.0.0.1:62134/mcp"]
let searchThreads = ["browser.t3.search", "Docs"]

@MainActor func waitForDesktop(_ scene: BrowserScene) async throws {
  try await waitUntil { scene.location?.checkingDesktop != true }
}

@MainActor func searchResponse(_ runtime: BrowserRuntime, _ query: String = "@t3") async throws
  -> Message
{
  var response: Message = [:]
  try await waitUntil {
    response = try await runtime.perform(searchThreads + [query])
    return response["state"] as? String != "loading"
  }
  return response
}

@MainActor func results(_ runtime: BrowserRuntime, _ query: String) async throws -> [Message] {
  let response = try await searchResponse(runtime, query)
  try #require(response["state"] as? String == "ready")
  return try #require(response["threads"] as? [Message])
}
