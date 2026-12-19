import HyprIPC
import Testing

@testable import HyprMacKit

@Test func browserLinkCommandsAcceptOnlyExplicitWebTargetsThroughCLIAndMCP() throws {
  for target in ["new_window", "new_tab", "window:Manuals"] {
    let url = "https://example.org/help?file=a%20b#details"
    let request = try Wire.decode(Client.request(["browser", "link", "open", target, url]))
    #expect(request["method"] as? String == "browser.link.open")
    #expect(request["params"] as? [String: String] == ["target": target, "url": url])
    let call = try Wire.encode([
      "jsonrpc": "2.0", "id": 8, "method": "tools/call",
      "params": ["name": "browser_link_open", "arguments": ["target": target, "url": url]]
        as Message,
    ])
    var received: [[String]] = []
    _ = RPC.reply(call, mcp: true) {
      received.append($0)
      return ["ok": true]
    }
    #expect(received == [["browser.link.open", target, url]])
  }
  for invalid in ["current", "window:current", "window:", "other"] {
    #expect(throws: CommandError.self) {
      try Client.request(["browser", "link", "open", invalid, "https://example.org"])
    }
  }
  #expect(throws: CommandError.self) {
    try Client.request(["browser", "link", "open", "new_tab", "file:///tmp/x"])
  }
}
