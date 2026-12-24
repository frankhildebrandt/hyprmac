import Foundation
import Testing

@testable import HyprMacKit

private func agentExamples() throws -> [Object] {
  let guide = project.appending(path: "site/src/agents.json")
  let content = try RPC.decode(String(contentsOf: guide, encoding: .utf8))
  return try #require(content["examples"] as? [Object])
}

@Test(arguments: ["desktop", "browser", "voice", "avatar"])
func agentGuideStartsEachAppWithAReadOnlyStatus(_ domain: String) throws {
  let first = try #require(agentExamples().first { ($0["cli"] as? [String])?.first == domain })
  #expect(first["cli"] as? [String] == [domain, "status"])
  #expect(first["readOnly"] as? Bool == true)
}

@Test func agentGuideExamplesRequestTheSameCommandOverCLIAndMCP() throws {
  for example in try agentExamples() {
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

/// An agent trusts this flag, so only the listed ways to read may claim it.
@Test func onlyReadingCommandsAreMarkedAsReadOnly() throws {
  let reading: Set = ["status", "list", "search", "since"]
  for example in try agentExamples() {
    let tool = try #require((example["mcp"] as? Object)?["name"] as? String)
    let verb = try #require(tool.split(separator: "_").last)
    #expect(example["readOnly"] as? Bool == reading.contains(String(verb)), "\(tool)")
  }
}

@Test func theTerminalGuideStartsWithAReadOnlyListOfSessions() throws {
  let first = try #require(agentExamples().first { ($0["cli"] as? [String])?.first == "terminal" })
  #expect(first["cli"] as? [String] == ["terminal", "session", "list"])
  #expect(first["readOnly"] as? Bool == true)
  let tool = try #require(first["mcp"] as? Object)
  #expect(tool["name"] as? String == "terminal_session_list")
}
