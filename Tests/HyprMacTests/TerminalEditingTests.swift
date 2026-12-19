import Foundation
import HyprIPC
import Testing

@testable import HyprMacKit

@Test func terminalClipboardCommandsRequestOnlyALocalAction() throws {
  for verb in ["copy", "paste"] {
    let name = "terminal." + verb
    let cli = try Client.request(["terminal", verb])
    #expect(try Wire.decode(cli)["method"] as? String == name)
    #expect(throws: CommandError.self) { try Client.request([name, "text"]) }
    var settings = Settings()
    try settings.apply(["bind", "ctrl+alt+x", name])
    #expect(settings.bindings["ctrl+alt+x"] == [name])
    let call = """
      {"jsonrpc":"2.0","id":9,"method":"tools/call",
       "params":{"name":"terminal_\(verb)","arguments":{}}}
      """
    var actions: [[String]] = []
    let reply = RPC.reply(call, mcp: true) { args in
      actions.append(args)
      return ["accepted": true]
    }
    #expect(reply?.contains("accepted") == true)
    let extra = call.replacingOccurrences(of: "{}", with: #"{"text":"hello"}"#)
    let bad = RPC.reply(extra, mcp: true) {
      actions.append($0)
      return [:]
    }
    #expect(bad?.contains("-32602") == true)
    let desktop = RPC.reply(cli, mcp: false) {
      actions.append($0)
      return [:]
    }
    #expect(desktop?.contains("-32601") == true)
    #expect(actions == [[name]])
  }
}

@Test func clipboardRequestsGoOnlyToTheCurrentTerminalProcess() throws {
  let session = UUID()
  let terminal = Endpoint.terminal(getpid())
  let directory = terminal.directory(session: session)
  #expect(directory != Endpoint.terminal(getpid() + 1).directory(session: session))
  #expect(directory != terminal.directory(session: nil))
  defer { try? FileManager.default.removeItem(at: directory) }
  let server = try LocalServer(directory: directory) { line in
    Wire.reply(line, commands: TerminalCommand.actions) { _ in ["accepted": true] }
  }
  defer { server.stop() }
  for args in [["terminal", "paste"], ["terminal.copy"]] {
    let reply = try Client.call(args, session: session)
    #expect(reply as? [String: Bool] == ["accepted": true])
  }
  #expect(throws: CommandError.self) { try Client.call(["desktop.status"], session: session) }
}
