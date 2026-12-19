import Foundation
import Testing

@testable import HyprMacKit

@Test func windowCommandsCanOnlyTargetAConfirmedInstalledProcess() throws {
  let url = URL(filePath: "/Applications/HyprTerm.app", directoryHint: .isDirectory)
  let identifier = "de.frankhildebrandt.HyprTerm.experiment"
  for (session, location, bundle, pid) in [
    (UUID(), url, identifier, pid_t(7)), (nil, url, "com.apple.Terminal", 7),
    (nil, URL(filePath: "/tmp/HyprTerm.app"), identifier, 7),
    (nil, url, identifier, 0), (nil, url, identifier, -1),
  ] {
    #expect(throws: CommandError.self) {
      try TerminalLaunch.installedPID(pid, session: session, url: location, identifier: bundle)
    }
  }
  #expect(try TerminalLaunch.installedPID(7, session: nil, url: url, identifier: identifier) == 7)
}

@Test func terminalClosureTakesNoForceOrTargetArgumentFromLuaCLIOrMCP() throws {
  var settings = Settings()
  try settings.apply(["bind", "ctrl+alt+x", "app.close_terminal"])
  let action = try #require(settings.bindings["ctrl+alt+x"])
  let cli = try Client.request(["app", "close_terminal"])
  let mcp = """
    {"jsonrpc":"2.0","id":9,"method":"tools/call",
    "params":{"name":"app_close_terminal","arguments":{}}}
    """
  var requests: [[String]] = []
  for (request, adapter) in [(cli, false), (mcp, true)] {
    _ = RPC.reply(request, mcp: adapter) { args in
      requests.append(args)
      return ["accepted": true]
    }
  }
  #expect(requests == [action, action])
  #expect(throws: CommandError.self) { try Client.request(["app", "close_terminal", "force"]) }
}
