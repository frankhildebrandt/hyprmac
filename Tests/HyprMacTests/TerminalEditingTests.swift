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
    #expect(try mcpCall("terminal_" + verb).args == [[name]])
    let extra = try mcpCall("terminal_" + verb, ["text": "hello"])
    #expect(extra.args.isEmpty && extra.error == -32602)
    let desktop = try Dispatched(cli, mcp: false)
    #expect(desktop.args.isEmpty && desktop.error == -32601)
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
