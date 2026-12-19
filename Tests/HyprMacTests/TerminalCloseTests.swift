import Foundation
import Testing

@testable import HyprMacKit

@Test @MainActor func onlyTheActiveInstalledTerminalReceivesANormalQuitRequest() throws {
  let url = URL(filePath: "/Applications/HyprTerm.app", directoryHint: .isDirectory)
  let identifier = "de.frankhildebrandt.HyprTerm.experiment"
  var requests = 0
  for (session, location, bundle) in [
    (UUID(), url, identifier), (nil, url, "com.apple.Terminal"),
    (nil, URL(filePath: "/tmp/HyprTerm.app"), identifier),
  ] {
    #expect(throws: CommandError.self) {
      try TerminalLaunch.requestClose(session: session, url: location, identifier: bundle) {
        requests += 1
        return true
      }
    }
  }
  #expect(requests == 0)
  try TerminalLaunch.requestClose(session: nil, url: url, identifier: identifier) {
    requests += 1
    return true
  }
  #expect(requests == 1)
  #expect(throws: CommandError.self) {
    try TerminalLaunch.requestClose(session: nil, url: url, identifier: identifier) { false }
  }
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
