import Foundation
import HyprIPC
import Testing

@testable import HyprMacKit

@Test func globalToolShortcutsSendOnlyTheConfiguredNameViaLuaCLIAndMCP() throws {
  var settings = Settings()
  try settings.apply(["bind", "ctrl+alt+b", "app.open_terminal_tool", "stats-2"])
  let action = try #require(settings.bindings["ctrl+alt+b"])
  let cli = try Client.request(["app", "open_terminal_tool", "stats-2"])
  let mcp = """
    {"jsonrpc":"2.0","id":9,"method":"tools/call",
    "params":{"name":"app_open_terminal_tool","arguments":{"name":"stats-2"}}}
    """
  var requests: [[String]] = []
  for (request, adapter) in [(cli, false), (mcp, true)] {
    _ = RPC.reply(request, mcp: adapter) { args in
      requests.append(args)
      return ["accepted": true]
    }
  }
  #expect(action == ["app.open_terminal_tool", "stats-2"])
  #expect(requests == [action, action])
}

@Test func aToolRequestCannotSupplyAnExecutableOrAdditionalArguments() throws {
  for name in [
    "", "/bin/sh", ".", "..", "ls -la", "a;ls", "abc\n", String(repeating: "x", count: 65),
  ] {
    #expect(throws: CommandError.self) { try Client.request(["app.open_terminal_tool", name]) }
  }
  #expect(throws: CommandError.self) {
    try Client.request(["app", "open_terminal_tool", "nvim", "--cmd", "anything"])
  }
  let mcp = """
    {"jsonrpc":"2.0","id":9,"method":"tools/call",
    "params":{"name":"app_open_terminal_tool","arguments":{"name":"stats","program":"another"}}}
    """
  var calls = 0
  _ = RPC.reply(mcp, mcp: true) { _ in
    calls += 1
    return ["accepted": true]
  }
  #expect(calls == 0)
}

@Test @MainActor func newAndToolRequestsBypassDockReopenWhenHyprTermIsAlreadyRunning() async throws
{
  let launch = try TerminalLaunch(session: nil) { _ in "de.frankhildebrandt.HyprTerm.experiment" }
  let command = try #require(try TerminalWindowCommand(["app.open_terminal_tool", "monitor"]))
  #expect(command == .tool(try TerminalToolCommand("monitor")))
  for requested in [command, .new] {
    var received: [TerminalWindowCommand] = []
    try await launch.openWindow(
      requested, running: { 99 },
      start: {
        Issue.record("The Dock must not open the picker or an implicit shell")
        return 88
      },
      send: { command, pid in
        #expect(pid == 99)
        received.append(command)
      })
    #expect(received == [requested])
  }
}

@Test @MainActor func aColdToolLaunchDeliversOnlyOneNamedRequestEvenAfterAnError() async throws {
  let launch = try TerminalLaunch(session: nil) { _ in "de.frankhildebrandt.HyprTerm.experiment" }
  let request = TerminalWindowCommand.tool(try TerminalToolCommand("editor"))
  var starts = 0
  var calls: [TerminalWindowCommand] = []
  do {
    try await launch.openWindow(
      request, running: { nil },
      start: {
        starts += 1
        return 88
      },
      send: { command, pid in
        #expect(pid == 88)
        calls.append(command)
        throw CommandError("No confirmation")
      })
    Issue.record("Delivery failure must be reported")
  } catch let error as CommandError {
    #expect(error.message == "No confirmation")
  }
  #expect(starts == 1)
  #expect(calls == [request])
}
