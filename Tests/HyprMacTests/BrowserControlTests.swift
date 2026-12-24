import Foundation
import HyprIPC
import Testing

@testable import HyprMacKit

@Test func cliAndMcpUseTheSameNamedWindowCommandWithoutExposingItOnTheDesktop() throws {
  let cli = try Client.request(["browser", "window", "activate", "Development"])
  let request = try RPC.decode(cli)
  #expect(request["method"] as? String == "browser.window.activate")
  #expect(request["params"] as? [String: String] == ["window": "Development"])
  let call = try mcpCall("browser_window_activate", ["window": "Development"])
  #expect(call.args == [["browser.window.activate", "Development"]])
  let rejected = try Dispatched(cli, mcp: false)
  #expect(rejected.args.isEmpty && rejected.error == -32601)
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
      Wire.reply(line, commands: Command.all) { _ in [:] }
    }
  }
  await #expect(throws: CommandError.self) {
    try await AppBinding.send(["browser.status"], session: session, launch: startTestServer)
  }
  #expect(launches == 0)
  for _ in 1...2 {
    try await AppBinding.send(
      ["browser.window.activate", "Docs"], session: session, launch: startTestServer)
  }
  #expect(launches == 1)
}

@Test func mcpAdvertisesExactlyTheTwoPinScopesUnderstoodByTheCLI() throws {
  let command = try Command.parse(["browser.tab.pin", "Docs", "current", "window"])
  #expect(try command.field("scope")["enum"] as? [String] == ["workspace", "window"])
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
  let args = ["browser.t3.open", "Docs", "window", link]
  #expect(try mcpCall("browser_t3_open", params).args == [args])
  #expect(try Command.parse(args).field("placement")["enum"] as? [String] == ["tab", "window"])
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
  try await AppBinding.send(["browser.update.check"], session: session) {
    Issue.record("An update check must not launch HyprBrowser")
  }
}
