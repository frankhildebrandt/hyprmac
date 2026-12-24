import Testing

@testable import HyprMacKit

@Test func theSearchAndItsActionsReachHyprMacViaCLIAndMCP() throws {
  for (cli, method) in [
    (["launcher", "show"], "launcher.show"), (["launcher", "list"], "launcher.list"),
    (["window", "activate", "1-2-3"], "window.activate"),
    (["action", "run", "Morning Coffee"], "action.run"),
    (["app", "open", "com.apple.mail"], "app.open"),
  ] {
    #expect(try RPC.decode(Client.request(cli))["method"] as? String == method)
    #expect(OtherApp([method]) == nil)
    #expect(Command.desktop.contains { $0.name == method })
  }
}

@Test func commandsOfOtherAppsLeaveHyprMac() {
  #expect(OtherApp(["browser.tab.select", "A", "1"]) == .browser)
  #expect(OtherApp(["terminal.copy"]) == .terminal)
  #expect(OtherApp(["voice.start"]) == .voice)
  #expect(OtherApp(["avatar.activate"]) == .avatar)
}
