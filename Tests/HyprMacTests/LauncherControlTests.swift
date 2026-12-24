import HyprIPC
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
    #expect(ToolApp.other(for: [method]) == nil)
    #expect(Command.desktop.contains { $0.name == method })
  }
}

@Test func commandsOfOtherAppsLeaveHyprMac() {
  #expect(ToolApp.other(for: ["browser.tab.select", "A", "1"]) == .browser)
  #expect(ToolApp.other(for: ["terminal.copy"]) == .terminal)
  #expect(ToolApp.other(for: ["voice.start"]) == .voice)
  #expect(ToolApp.other(for: ["avatar.activate"]) == .avatar)
}
