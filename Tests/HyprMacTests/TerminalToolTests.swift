import Foundation
import HyprIPC
import Testing

@testable import HyprMacKit

@Test func globalToolShortcutsSendOnlyTheConfiguredNameViaLuaCLIAndMCP() throws {
  var settings = Settings()
  try settings.apply(["bind", "ctrl+alt+b", "app.open_terminal_tool", "stats-2"])
  let action = try #require(settings.bindings["ctrl+alt+b"])
  let cli = try Client.request(["app", "open_terminal_tool", "stats-2"])
  #expect(action == ["app.open_terminal_tool", "stats-2"])
  #expect(try Dispatched(cli, mcp: false).args == [action])
  #expect(try mcpCall("app_open_terminal_tool", ["name": "stats-2"]).args == [action])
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
  let extra = try mcpCall("app_open_terminal_tool", ["name": "stats", "program": "another"])
  #expect(extra.args.isEmpty)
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
  let error = await #expect(throws: CommandError.self) {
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
  }
  #expect(error?.message == "No confirmation")
  #expect(starts == 1)
  #expect(calls == [request])
}
