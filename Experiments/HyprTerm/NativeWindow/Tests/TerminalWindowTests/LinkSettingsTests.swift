import Foundation
import HyprIPC
import TerminalWindow
import Testing

@Test func linksDefaultToOneBrowserWindowPerClickEvenWithoutLua() {
  let missing = URL.temporaryDirectory.appending(path: UUID().uuidString)
  #expect(WindowSettings(config: missing).linkTarget == .newWindow)
}

@Test(
  .enabled(if: FileManager.default.isExecutableFile(atPath: "/opt/homebrew/opt/luajit/bin/luajit")))
func thePersonalTerminalLuaSelectsTheBrowserDestination() throws {
  let url = URL.temporaryDirectory.appending(path: UUID().uuidString)
  defer { try? FileManager.default.removeItem(at: url) }
  for (value, target) in [
    ("new_window", BrowserLinkTarget.newWindow), ("new_tab", .newTab),
    ("window:Terminal", .named("Terminal")), ("window:Mein Projekt", .named("Mein Projekt")),
  ] {
    let source = """
      option("link_target", "\(value)")
      bind("cmd+p", "terminal.session.show")
      """
    try source.write(to: url, atomically: true, encoding: .utf8)
    let settings = WindowSettings(config: url)
    #expect(settings.linkTarget == target)
    #expect(settings.applying(TerminalAppearance()).linkTarget == target)
    #expect(settings.sessionKey == "p")
    #expect(target.rawValue == value)
  }
}

@Test func linkTargetsUseTheSameUnambiguousNamesAsTheBrowser() {
  for input in [
    "new", "tab", "window:", "window:current", "window: private", "window:docs\n",
    "window:" + UUID().uuidString, "window:" + String(repeating: "ü", count: 129),
    "window:a\u{0}b",
  ] {
    #expect(BrowserLinkTarget(rawValue: input) == nil)
  }
}
