import Testing

@testable import HyprMacKit

struct WorkspaceAppCommandTests {
  @Test func theBundleLengthLimitAppliesPerApp() throws {
    let rows = String(repeating: "a", count: 256) + ",com.example.b"
    #expect(throws: Never.self) { try Client.request(["workspace", "set_apps", "6", rows]) }
  }

  @Test(arguments: [
    ["set_apps", " ", "a"], ["clear_apps", " "], ["set_apps", "6", "a,,"],
    ["set_apps", "6", "a,b+"], ["set_apps", "6", "a+b,a"], ["set_apps", "6", "1:2:a"],
    ["set_apps", "6", "0:a"], ["set_apps", "6", "nan:a"], ["set_apps", "6", "com.*"],
  ])
  func invalidAppCommandsAreRejectedBeforeDispatch(_ args: [String]) {
    #expect(throws: CommandError.self) { try Client.request(["workspace"] + args) }
  }

  @Test func clearingAppRowsKeepsTheDisplayRule() throws {
    var settings = Settings()
    try settings.apply(["workspace", "6", "portrait", "master", "a,b"])
    let request = try Client.request(["workspace", "clear_apps", "6"])
    let reply = RPC.reply(request, mcp: false) { args in
      try settings.apply(args)
      return ["accepted": true]
    }
    try #require(try RPC.decode(reply ?? "")["result"] != nil)
    #expect(try settings.workspaceRules["6"] == WorkspaceRule(monitor: "portrait", layout: .master))
  }

  @Test func changingTheMonitorPreservesTheAppRows() throws {
    var settings = Settings()
    try settings.apply(["workspace", "6", "portrait", "dwindle", "a,b,c+d"])
    try settings.apply(["workspace.set_rule", "6", "main", "master"])
    let status = Desktop().workspaceRuleStatus(settings.workspaceRules, snapshot: nil)
    #expect(status["6"]?["apps"] as? [[String]] == [["a"], ["b"], ["c", "d"]])
    #expect(status["6"]?["monitor"] as? String == "main")
  }

  @Test(arguments: [false, true])
  func cliAndMCPSetTemporaryAppRowsOnAnExistingRule(_ mcp: Bool) throws {
    var settings = Settings()
    try settings.apply(["workspace.set_rule", "6", "portrait", "master"])
    let rows = "37:com.example.a,37:com.example.b,26:com.example.c+com.example.d"
    let request =
      mcp
      ? try RPC.encode([
        "jsonrpc": "2.0", "id": 1, "method": "tools/call",
        "params": ["name": "workspace_set_apps", "arguments": ["workspace": "6", "apps": rows]],
      ])
      : try Client.request(["workspace", "set_apps", "6", rows])
    let reply = RPC.reply(request, mcp: mcp) { args in
      try settings.apply(args)
      return ["accepted": true]
    }
    try #require(try RPC.decode(reply ?? "")["result"] != nil)
    let rule = try #require(
      Desktop().workspaceRuleStatus(settings.workspaceRules, snapshot: nil)["6"])
    #expect(rule["monitor"] as? String == "portrait")
    #expect(rule["initialLayout"] as? String == "master")
    #expect(rule["weights"] as? [Double] == [37, 37, 26])
    #expect(
      rule["apps"] as? [[String]]
        == [["com.example.a"], ["com.example.b"], ["com.example.c", "com.example.d"]])
  }
}
