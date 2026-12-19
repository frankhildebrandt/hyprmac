import Foundation
import Testing

@testable import HyprMacKit

@Test func aNewTerminalUsesTheSameArgumentFreeCommandFromLuaCLIAndMCP() throws {
  var settings = Settings()
  #expect(settings.bindings.isEmpty)
  try settings.apply(["bind", "ctrl+alt+cmd+return", "app.new_terminal"])
  let action = try #require(settings.bindings["ctrl+alt+cmd+return"])
  #expect(try Shortcut("ctrl+alt+cmd+return") != Shortcut("ctrl+alt+return"))
  let cli = try Client.request(["app", "new_terminal"])
  let mcp = """
    {"jsonrpc":"2.0","id":9,"method":"tools/call",
    "params":{"name":"app_new_terminal","arguments":{}}}
    """
  var requests: [[String]] = []
  for (request, adapter) in [(cli, false), (mcp, true)] {
    _ = RPC.reply(request, mcp: adapter) { args in
      requests.append(args)
      return ["accepted": true]
    }
  }
  #expect(requests == [action, action])
  #expect(throws: CommandError.self) { try Client.request(["app", "new_terminal", "pwd"]) }
}

@Test @MainActor func aTerminalRequestReusesTheInstalledAppWithoutOpeningAnImplicitWindow() throws {
  let launch = try TerminalLaunch(session: nil) { url in
    #expect(url.path == "/Applications/HyprTerm.app")
    return "de.frankhildebrandt.HyprTerm.experiment"
  }
  #expect(!launch.configuration.createsNewApplicationInstance)
  #expect(launch.configuration.activates)
  #expect(launch.configuration.arguments == ["--await-window"])
}

@Test @MainActor func isolatedDesktopSessionsCannotLaunchTheUsersShell() {
  #expect(throws: CommandError.self) {
    try TerminalLaunch(session: UUID()) { _ in "de.frankhildebrandt.HyprTerm.experiment" }
  }
}

@Test @MainActor func missingOrUnrelatedAppsCannotHandleTerminalLaunches() {
  for identifier in [nil, "com.apple.Terminal"] {
    #expect(throws: CommandError.self) {
      try TerminalLaunch(session: nil) { _ in identifier }
    }
  }
}
