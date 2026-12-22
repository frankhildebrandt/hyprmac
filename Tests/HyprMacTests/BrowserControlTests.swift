import Foundation
import HyprIPC
import Testing

@testable import HyprMacKit

@Test func bothT3WebCommandsAdvertiseTheRunningLocalDesktop() throws {
  for args in [
    ["browser.t3.search", "Docs", "@t3"],
    ["browser.t3.open_web", "Docs", "current", "t3-thread://v2/env/thread"],
  ] {
    let command = try Command.parse(args)
    let description = try #require(command.schema["description"] as? String)
    #expect(description.contains("local T3 desktop"))
    #expect(!description.contains("app.t3.codes"))
  }
}

@Test func cliAndMcpUseTheSameNamedWindowCommandWithoutExposingItOnTheDesktop() throws {
  let cli = try Client.request(["browser", "window", "activate", "Development"])
  let request = try RPC.decode(cli)
  #expect(request["method"] as? String == "browser.window.activate")
  #expect(request["params"] as? [String: String] == ["window": "Development"])
  let mcp = """
    {"jsonrpc":"2.0","id":9,"method":"tools/call",
    "params":{"name":"browser_window_activate","arguments":{"window":"Development"}}}
    """.replacingOccurrences(of: "\n", with: "")
  var received: [[String]] = []
  let reply = RPC.reply(mcp, mcp: true) {
    received.append($0)
    return ["ok": true]
  }
  #expect(reply?.contains("result") == true)
  let rejected = RPC.reply(cli, mcp: false) {
    received.append($0)
    return [:]
  }
  #expect(rejected?.contains("-32601") == true)
  #expect(received == [["browser.window.activate", "Development"]])
}

@Test func aBrowserRequestReachesOnlyItsOwnRunningServer() throws {
  let session = UUID()
  let directory = Endpoint.browser.directory(session: session)
  defer { try? FileManager.default.removeItem(at: directory) }
  let server = try LocalServer(directory: directory) { line in
    Wire.reply(line, commands: Command.all) { args in ["received": args] }
  }
  defer { server.stop() }
  let reply = try Client.call(["browser", "window", "activate", "Work"], session: session)
  #expect(reply["received"] as? [String] == ["browser.window.activate", "Work"])
  #expect(throws: CommandError.self) { try Client.call(["desktop.status"], session: session) }
}

@Test func browserValidationAcceptsLongWebAddressesButRejectsInvalidLuaArguments() throws {
  let longURL = "https://example.com/" + String(repeating: "a", count: 1000)
  let request = try Client.request(["browser", "tab", "open", "Docs", longURL])
  #expect(request.contains("browser.tab.open"))
  for invalid in [
    ["browser.tab.list", "Docs", "-1"], ["browser.tab.select", "Docs", "invalid"],
    ["browser.tab.open", "Docs", "file:///etc/hosts"], ["browser.window.activate", " bad"],
    ["browser.workspace.create", "current"], ["browser.window.rename", "Docs", UUID().uuidString],
  ] {
    #expect(throws: CommandError.self) { try Command.parse(invalid) }
  }
}

@Test @MainActor func onlyExplicitWindowActivationCanAskForBrowserLaunch() async throws {
  let session = UUID()
  let directory = Endpoint.browser.directory(session: session)
  defer { try? FileManager.default.removeItem(at: directory) }
  var server: LocalServer?
  defer { server?.stop() }
  var launches = 0
  func startTestServer() async throws {
    launches += 1
    server = try LocalServer(directory: directory) { line in
      Wire.reply(line, commands: Command.all) { args in ["accepted": args[1] == "Docs"] }
    }
  }
  await #expect(throws: CommandError.self) {
    try await BrowserBinding.send(["browser.status"], session: session, launch: startTestServer)
  }
  #expect(launches == 0)
  for _ in 1...2 {
    try await BrowserBinding.send(
      ["browser.window.activate", "Docs"], session: session, launch: startTestServer)
  }
  #expect(launches == 1)
}

@Test func mcpAdvertisesExactlyTheTwoPinScopesUnderstoodByTheCLI() throws {
  let command = try Command.parse(["browser.tab.pin", "Docs", "current", "window"])
  let schema = try #require(command.schema["inputSchema"] as? Object)
  let fields = try #require(schema["properties"] as? Object)
  let scope = try #require(fields["scope"] as? Object)
  #expect(scope["enum"] as? [String] == ["workspace", "window"])
  #expect(throws: CommandError.self) {
    try Client.request(["browser", "tab", "pin", "Docs", "current", "global"])
  }
}

@Test func t3LinkKeepsOpaqueIDsThroughCLIAndMCPAndOffersExactlyTwoPlacements() throws {
  let link = "t3-thread://v2/env:one/thread:task:command%3Amcp"
  let cli = try Client.request(["browser", "t3", "open", "Docs", "window", link])
  let request = try RPC.decode(cli)
  let params = try #require(request["params"] as? [String: String])
  #expect(params == ["window": "Docs", "placement": "window", "link": link])
  let mcp = try RPC.encode([
    "jsonrpc": "2.0", "id": 9, "method": "tools/call",
    "params": ["name": "browser_t3_open", "arguments": params] as Object,
  ])
  var calls: [[String]] = []
  _ = RPC.reply(mcp, mcp: true) {
    calls.append($0)
    return [:]
  }
  #expect(calls == [["browser.t3.open", "Docs", "window", link]])
  let command = try Command.parse(calls[0])
  let schema = try #require(command.schema["inputSchema"] as? Object)
  let fields = try #require(schema["properties"] as? Object)
  let placement = try #require(fields["placement"] as? Object)
  #expect(placement["enum"] as? [String] == ["tab", "window"])
}

@Test func t3WebCommandsUseTheSameArgumentsOverCLIAndMCP() throws {
  for (name, args, fields) in [
    ("search", ["@t3 docs"], ["query": "@t3 docs"]),
    (
      "open_web", ["new", "t3-thread://v2/env/thread"],
      ["destination": "new", "input": "t3-thread://v2/env/thread"]
    ),
  ] {
    let request = try RPC.decode(Client.request(["browser", "t3", name, "Docs"] + args))
    var params = fields
    params["window"] = "Docs"
    #expect(request["params"] as? [String: String] == params)
    let mcp = try RPC.encode([
      "jsonrpc": "2.0", "id": 9, "method": "tools/call",
      "params": ["name": "browser_t3_" + name, "arguments": params] as Object,
    ])
    var calls: [[String]] = []
    _ = RPC.reply(mcp, mcp: true) {
      calls.append($0)
      return [:]
    }
    #expect(calls == [["browser.t3." + name, "Docs"] + args])
  }
}

@MainActor @Test func aGlobalBrowserUpdateBindingUsesTheRunningBrowserOnly() async throws {
  let session = UUID()
  let directory = Endpoint.browser.directory(session: session)
  defer { try? FileManager.default.removeItem(at: directory) }
  let server = try LocalServer(directory: directory) { line in
    Wire.reply(line, commands: Command.all) { args in
      #expect(args == ["browser.update.check"])
      return ["accepted": true]
    }
  }
  defer { server.stop() }
  try await BrowserBinding.send(["browser.update.check"], session: session) {
    Issue.record("An update check must not launch HyprBrowser")
  }
}
