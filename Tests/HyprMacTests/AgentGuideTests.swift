import Foundation
import Testing

@testable import HyprMacKit

@Test func agentGuideExamplesRequestTheSameCommandOverCLIAndMCP() throws {
  let guide = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
    .appendingPathComponent("../../site/src/agents.json")
  let content = try RPC.decode(String(contentsOf: guide, encoding: .utf8))
  let examples = try #require(content["examples"] as? [Object])
  #expect(!examples.isEmpty)

  for example in examples {
    let cli = try #require(example["cli"] as? [String])
    let tool = try #require(example["mcp"] as? Object)
    let request = try RPC.encode([
      "jsonrpc": "2.0", "id": 1, "method": "tools/call", "params": tool,
    ])
    var forwarded: String?
    _ = RPC.reply(request, mcp: true) { args in
      forwarded = try Client.request(args)
      return [:]
    }
    let expected = try Client.request(cli)
    #expect(forwarded == expected)
  }
}
