import Foundation
import Testing

@testable import HyprMacKit

@Test func aNewTerminalUsesTheSameArgumentFreeCommandFromLuaCLIAndMCP() throws {
  var settings = Settings()
  try settings.apply(["bind", "ctrl+alt+cmd+return", "app.new_terminal"])
  let action = try #require(settings.bindings["ctrl+alt+cmd+return"])
  #expect(try Shortcut("ctrl+alt+cmd+return") != Shortcut("ctrl+alt+return"))
  let cli = try Client.request(["app", "new_terminal"])
  #expect(try Dispatched(cli, mcp: false).args == [action])
  #expect(try mcpCall("app_new_terminal").args == [action])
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
