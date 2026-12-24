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

@Test func luaDeclaresOptionsBindingsAndRules() throws {
  let config = try Settings.load(
    """
    option("gap", 6 * 2)
    for i=1,3 do bind("ctrl+alt+"..i,"workspace.focus",i) end
    rule("com.example","code",true,"Report")
    """)
  #expect(config.gap == 12)
  #expect(config.bindings["ctrl+alt+2"] == ["workspace.focus", "2"])
  #expect(config.rules.first?.floating == true)
}

@Test func mcpAndLocalRPCDispatchTheSameTypedArguments() throws {
  let local =
    #"{"jsonrpc":"2.0","id":7,"method":"window.set_floating","params":{"window":"42","floating":false}}"#
  let expected = [["window.set_floating", "42", "false"]]
  #expect(try Dispatched(local, mcp: false).args == expected)
  let call = try mcpCall("window_set_floating", ["window": "42", "floating": false])
  #expect(call.args == expected)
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

@Test(arguments: [
  "bind('alt+ctrl+x','layout.set','master') bind('ctrl+alt+x','layout.set','dwindle')",
  "bind('alt+x','unknown')",
])
func aRepeatedShortcutOrAnUnknownCommandRejectsTheConfiguration(_ source: String) {
  #expect(throws: CommandError.self) { try Settings.load(source) }
}

@Test(arguments: ["'fr'", "300"])
func aMisspelledOptionIsReportedAsUnknown(_ value: String) {
  let error = #expect(throws: CommandError.self) {
    try Settings.load("option('langauge', \(value))")
  }
  #expect(error?.message.contains("Unknown option") == true)
}

@Test func windowDropAcceptsSignedScreenCoordinatesAndAdvertisesNumbersToMCP() throws {
  let command = try Command.parse(["window.drop", "focused", "-153.5", "0"])
  #expect(command.tool == "window_drop")
  #expect(try command.field("x")["type"] as? String == "number")
  #expect(try command.field("y")["type"] as? String == "number")
  for value in ["nan", "infinity", "true", "left"] {
    #expect(throws: CommandError.self) { try Command.parse(["window.drop", "a", "20", value]) }
  }
}
