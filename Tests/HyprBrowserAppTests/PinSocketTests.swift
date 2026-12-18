import Foundation
import HyprBrowserApp
import HyprIPC
import Testing

@Test @MainActor func theBrowserSocketPagesLongPinAddressesWithoutTruncatingOrSkippingTabs()
  async throws
{
  let session = UUID()
  let environment = try BrowserEnvironment(sessionID: session.uuidString)
  defer { try? FileManager.default.removeItem(at: environment.root) }
  let browser = BrowserRuntime(environment: environment) { _, _, _ in }
  try browser.start(waitingForActivation: true)
  defer { browser.stop() }
  try browser.execute(["browser.window.activate", "Docs"])
  let path = "https://docs.example/" + String(repeating: "/", count: 16_330)
  let addresses = (0..<20).map { path + String($0) }
  for address in addresses {
    try browser.execute(["browser.tab.open", "Docs", address])
    try browser.execute(["browser.tab.pin", "Docs", "current", "window"])
  }

  var starts: [String] = []
  var offset: Int? = 0
  while let start = offset {
    let line = try Wire.encode([
      "jsonrpc": "2.0", "id": 1, "method": "browser.tab.list",
      "params": ["window": "Docs", "offset": start] as Message,
    ])
    let reply = try await Task.detached {
      try Endpoint.browser.call(line, session: session)
    }.value
    let result = try #require(try Wire.decode(reply)["result"] as? Message)
    let rows = try #require(result["tabs"] as? [Message])
    try #require(!rows.isEmpty)
    starts += rows.compactMap { ($0["pin"] as? Message)?["start"] as? String }
    offset = result["next"] as? Int
    if let offset { try #require(offset == start + rows.count && offset < addresses.count) }
  }
  #expect(starts == addresses)
}
