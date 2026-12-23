import Foundation
import Testing

@testable import HyprMacKit

private func agentExamples() throws -> [Object] {
  let guide = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
    .appendingPathComponent("../../site/src/agents.json")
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

@Test func theAgentGuideFillsTheWheelBeforeDrawing() throws {
  let calls = try agentExamples().compactMap { example -> Object? in
    guard let tool = example["mcp"] as? Object, tool["name"] as? String == "avatar_prop_call",
      let args = tool["arguments"] as? Object, args["prop"] as? String == "lucky-wheel"
    else { return nil }
    #expect(example["readOnly"] as? Bool == false)
    return args
  }
  #expect(calls.compactMap { $0["function"] as? String } == ["fill", "draw", "spin"])
  let values = try #require(calls.first?["values"] as? Object)
  #expect(values["entries"] as? String == "Pizza\nSushi\nBurger\nSalat\nPasta")
}

@Test func theAgentGuideMarksPinActionsAsWritesAndCoversBothScopes() throws {
  let examples = try agentExamples().filter { example in
    guard let cli = example["cli"] as? [String], cli.count >= 3,
      cli.starts(with: ["browser", "tab"])
    else {
      return false
    }
    return ["pin", "unpin", "configure_pin", "open_start"].contains(cli[2])
  }
  let commands = try examples.map { example in
    #expect(example["readOnly"] as? Bool == false)
    let cli = try #require(example["cli"] as? [String])
    return cli[2] == "pin" ? "pin \(cli.last ?? "")" : cli[2]
  }
  #expect(Set(commands) == ["pin workspace", "pin window", "configure_pin", "open_start", "unpin"])
}

@Test func theAgentGuideDistinguishesThreadSearchFromOpeningAThread() throws {
  let examples = try agentExamples()
  for (name, readOnly) in [
    ("browser_t3_search", true), ("browser_t3_open_web", false), ("browser_t3_open", false),
  ] {
    let example = examples.first { ($0["mcp"] as? Object)?["name"] as? String == name }
    #expect(example?["readOnly"] as? Bool == readOnly, "Check the effect of \(name)")
  }
}

@Test func theTerminalGuideStartsWithAReadOnlyListOfSessions() throws {
  let first = try #require(agentExamples().first { ($0["cli"] as? [String])?.first == "terminal" })
  #expect(first["cli"] as? [String] == ["terminal", "session", "list"])
  #expect(first["readOnly"] as? Bool == true)
  let tool = try #require(first["mcp"] as? Object)
  #expect(tool["name"] as? String == "terminal_session_list")
}
