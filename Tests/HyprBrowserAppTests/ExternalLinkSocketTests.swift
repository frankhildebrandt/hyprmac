import Foundation
import HyprBrowserApp
import HyprBrowserKit
import HyprIPC
import Testing

@Test @MainActor
func theExternalTabSocketUsesRecentFocusWithoutGrantingCurrentToOtherCommands() async throws {
  let token = UUID()
  let environment = try BrowserEnvironment(sessionID: token.uuidString)
  defer { try? FileManager.default.removeItem(at: environment.root) }
  var effects: [BrowserEffect] = []
  let runtime = BrowserRuntime(environment: environment) { _, _, effect in effects.append(effect) }
  try runtime.start(waitingForActivation: true)
  defer { runtime.stop() }
  try runtime.execute(["browser.window.activate", "First"])
  try runtime.execute(["browser.window.activate", "Second"])
  let windows = try #require(runtime.session?.windows)
  runtime.didFocus(windows[1].id)
  runtime.didFocus(windows[0].id)
  let request =
    #"{"jsonrpc":"2.0","id":9,"method":"browser.link.open","params":{"target":"new_tab","url":"https://example.org"}}"#
  for window in windows {
    #expect(throws: CommandError.self) {
      try runtime.execute(["browser.navigate", "current", "https://example.com"])
    }
    let reply = try await browserSocketReply(request, session: token)
    let result = try #require(try Wire.decode(reply)["result"] as? Message)
    #expect(result["window"] as? String == window.id.uuidString)
    #expect(effects.last == .focus(window.id))
    #expect(try runtime.session?.window(window.id).selectedTab?.address == "https://example.org")
    try runtime.execute(["browser.window.close", window.id.uuidString])
  }
  let fallback = try await browserSocketReply(request, session: token)
  #expect(try Wire.decode(fallback)["error"] == nil)
  #expect(runtime.session?.windows.filter(\.isOpen).count == 1)
  #expect(runtime.session?.windows.last?.name == nil)
}

@Test @MainActor
func externalT3LinksFollowTheLocalOnlyRuleBeforeOpeningWindows() async throws {
  let token = UUID()
  let environment = try BrowserEnvironment(sessionID: token.uuidString)
  defer { try? FileManager.default.removeItem(at: environment.root) }
  let runtime = BrowserRuntime(
    environment: environment, discoverT3: { testDesktop }, present: { _, _, _ in })
  try runtime.start(waitingForActivation: true)
  defer { runtime.stop() }
  let command = ["browser.link.open", "new_window"]
  let share = "https://app.t3.codes/threads/env/thread%3A1"
  #expect(throws: T3DesktopUnavailable.self) { try runtime.execute(command + [share]) }
  for invalid in [
    share + "?prompt=x", share + "/more", "https://APP.t3.codes/env/thread",
    "https://app.t3.codes/other/thread", "https://app.t3.codes/../env/thread",
  ] {
    await #expect(throws: (any Error).self) { _ = try await runtime.perform(command + [invalid]) }
  }
  #expect(runtime.session?.windows.isEmpty == true)
  let request =
    #"{"jsonrpc":"2.0","id":9,"method":"browser.link.open","params":{"target":"new_window","url":"\#(share)"}}"#
  let reply = try await browserSocketReply(request, session: token)
  #expect(try Wire.decode(reply)["error"] == nil)
  #expect(runtime.session?.windows.count == 1)
  #expect(
    runtime.session?.windows.first?.selectedTab?.address == "http://127.0.0.1:62134/env/thread%3A1")
}
