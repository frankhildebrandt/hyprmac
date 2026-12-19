import Foundation
import HyprIPC
import Testing

@testable import HyprMacKit

@Test func sessionCommandsUseTheSameIdentifiersInCLIAndMCP() throws {
  let id = UUID().uuidString
  for verb in ["list", "activate", "show", "background"] {
    let args = verb == "activate" ? [id] : []
    let params = verb == "activate" ? ["id": id] : [:]
    let line = try Client.request(["terminal", "session", verb] + args)
    let request = try Wire.decode(line)
    let method = "terminal.session." + verb
    #expect(request["method"] as? String == method)
    #expect(request["params"] as? [String: String] == params)
    let call = try Wire.encode([
      "jsonrpc": "2.0", "id": 8, "method": "tools/call",
      "params": ["name": "terminal_session_" + verb, "arguments": params] as Message,
    ])
    var received: [[String]] = []
    let reply = RPC.reply(call, mcp: true) {
      received.append($0)
      return ["accepted": true]
    }
    #expect(reply?.contains("accepted") == true)
    #expect(received == [[method] + args])
    #expect(throws: CommandError.self) { try Client.request([method] + args + ["force"]) }
  }
  #expect(throws: CommandError.self) { try Client.request(["terminal.session.activate", "1"]) }
  #expect(throws: CommandError.self) { try Client.request(["terminal.session.end"]) }
}

@Test func sessionDiscoveryDoesNotRequireAFocusedShellOrLoosenEditingRules() {
  for method in ["terminal.session.list", "terminal.session.show", "terminal.session.activate"] {
    #expect(!TerminalLaunch.requiresFocus(method))
  }
  for method in [
    "terminal.session.background", "terminal.session.unknown", "terminal.copy",
    "terminal.paste", "terminal.view.set", "app.close_terminal",
  ] {
    #expect(TerminalLaunch.requiresFocus(method))
  }
}
