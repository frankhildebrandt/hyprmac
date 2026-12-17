import CoreGraphics
import Foundation
import HyprIPC
import Testing

@testable import HyprMacKit

@Test func commandsValidateExplicitBooleanValuesAndArity() throws {
  let command = try Command.parse(["window.set_floating", "7", "true"])
  #expect(command.fields == ["window", "floating"])
  #expect(throws: CommandError.self) { try Command.parse(["window.set_floating", "7", "yes"]) }
  #expect(throws: CommandError.self) { try Command.parse(["window.set_floating", "7"]) }
}

@Test func invalidLuaReloadLeavesTheWholePreviousConfigurationActive() throws {
  let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
  defer { try? FileManager.default.removeItem(at: url) }
  var config = Settings()
  try """
  option("gap", 6 * 2)
  for i=1,3 do bind("ctrl+alt+"..i,"workspace.focus",i) end
  rule("com.example","code",true,"Report")
  """.write(to: url, atomically: true, encoding: .utf8)
  try config.reload(url)
  #expect(config.gap == 12)
  #expect(config.bindings["ctrl+alt+2"] == ["workspace.focus", "2"])
  #expect(config.rules.first?.floating == true)
  try "option('gap', 100)\nbind('alt+x','unknown')".write(
    to: url, atomically: true, encoding: .utf8)
  #expect(throws: CommandError.self) { try config.reload(url) }
  #expect(config.gap == 12)
  #expect(config.rules.count == 1)
}

@Test func mcpAndLocalRPCDispatchTheSameTypedArguments() throws {
  let mcp =
    #"{"jsonrpc":"2.0","id":13,"method":"tools/call","params":{"name":"window_set_floating","arguments":{"window":"42","floating":false}}}"#
  let local =
    #"{"jsonrpc":"2.0","id":7,"method":"window.set_floating","params":{"window":"42","floating":false}}"#
  var received: [[String]] = []
  for (request, adapter) in [(mcp, true), (local, false)] {
    let reply = RPC.reply(request, mcp: adapter) { args in
      received.append(args)
      return ["ok": true]
    }
    #expect(reply?.contains("result") == true)
  }
  #expect(
    received == [["window.set_floating", "42", "false"], ["window.set_floating", "42", "false"]])
}

@Test func mcpCanNegotiateAndDiscoverEveryActionWithoutRunningTheApp() throws {
  let initReply = RPC.reply(#"{"jsonrpc":"2.0","id":1,"method":"initialize"}"#, mcp: true) { _ in
    [:]
  }
  #expect(initReply?.contains("protocolVersion") == true)
  let list = RPC.reply(#"{"jsonrpc":"2.0","id":2,"method":"tools/list"}"#, mcp: true) { _ in [:] }
  let result = try #require(try RPC.decode(list ?? "")["result"] as? Object)
  let tools = try #require(result["tools"] as? [Object])
  #expect(Set(tools.compactMap { $0["name"] as? String }) == Set(Command.all.map(\.tool)))
}

@Test func socketDeliversOneLineAndProtectsTheEndpoint() throws {
  let directory = URL(fileURLWithPath: "/private/tmp").appendingPathComponent(UUID().uuidString)
  defer { try? FileManager.default.removeItem(at: directory) }
  let server = try LocalServer(directory: directory) { line in "received " + line }
  defer { server.stop() }
  let path = directory.appendingPathComponent("control.sock").path
  #expect(try LocalSocket.call(path, line: "request") == "received request")
  let attributes = try FileManager.default.attributesOfItem(atPath: path)
  #expect(attributes[.posixPermissions] as? Int == 0o600)
  #expect(throws: CommandError.self) { try LocalServer(directory: directory) { _ in nil } }
}

@Test func cliMapsDomainAndVerbToAnRPCRequest() throws {
  let request = try Client.request(["workspace", "focus", "work"])
  let data = try RPC.decode(request)
  #expect(data["method"] as? String == "workspace.focus")
  #expect((data["params"] as? [String: String]) == ["workspace": "work"])
}

@Test func invalidModifierAliasesCannotReplaceTheLastWorkingBindings() throws {
  let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
  defer { try? FileManager.default.removeItem(at: url) }
  var settings = Settings()
  let previous = settings.bindings
  try "bind('alt+ctrl+x','layout.set','master') bind('ctrl+alt+x','layout.set','dwindle')".write(
    to: url, atomically: true, encoding: .utf8)
  #expect(throws: CommandError.self) { try settings.reload(url) }
  #expect(settings.bindings == previous)
}

@Test func windowDropAcceptsSignedScreenCoordinatesAndAdvertisesNumbersToMCP() throws {
  let command = try Command.parse(["window.drop", "focused", "-153.5", "0"])
  #expect(command.tool == "window_drop")
  let schema = try #require(command.schema["inputSchema"] as? Object)
  let fields = try #require(schema["properties"] as? [String: [String: String]])
  #expect(fields["x"]?["type"] == "number")
  #expect(fields["y"]?["type"] == "number")
  for value in ["nan", "infinity", "true", "left"] {
    #expect(throws: CommandError.self) { try Command.parse(["window.drop", "a", "20", value]) }
  }
}
