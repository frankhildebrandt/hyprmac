import Foundation
import HyprBrowserKit
import HyprIPC
import Testing

func withConfig(_ source: String, _ run: (URL) throws -> Void) throws {
  let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
  defer { try? FileManager.default.removeItem(at: url) }
  try source.write(to: url, atomically: true, encoding: .utf8)
  try run(url)
}

@Test func luaCollectsBrowserProfilesAndNamedWindowPreferencesWithoutStartingTheApp() throws {
  try withConfig(
    """
    workspace("work")
    for _, name in ipairs({"Development","Docs"}) do
      window(name, {workspace="work", autostart=true, mode="horizontal", restore=false})
    end
    """
  ) { url in
    let config = try BrowserSettings.read(url)
    #expect(config.workspaces == ["work"])
    #expect(config.windows.map(\.name) == ["Development", "Docs"])
    #expect(config.windows.first?.workspace == "work")
    #expect(config.windows.first?.mode == .horizontal)
    #expect(config.windows.first?.autostart == true)
    #expect(config.windows.first?.restore == false)
  }
}

@Test func browserLuaRejectsAmbiguousNamesTyposAndMissingProfiles() throws {
  for source in [
    "window('Docs', {workspace='undefined'})", "window('Docs') window('Docs')",
    "workspace('a') workspace('a')", "window('Docs', {autostart='true'})",
    "window('Docs', {restore='false'})", "window('Docs', {mode='wrong'})",
    "window('Docs', {autoload=true})", "window('Docs', false)", "window('current')",
    "workspace('invalid ')", "window('Docs', {}, true)", "window(nil)", "workspace(123)",
    "return os.execute('invalid')",
  ] {
    try withConfig(source) { url in
      #expect(throws: CommandError.self) { try BrowserSettings.read(url) }
    }
  }
}

private func fault(_ source: String) throws -> String {
  var message: String?
  try withConfig(source) { url in
    message = #expect(throws: CommandError.self) { try BrowserSettings.read(url) }?.message
  }
  return try #require(message)
}

@Test func aFaultyBrowserConfigurationNamesItsLineAndReason() throws {
  for (source, message) in [
    ("\noption('modus', 'vertical')", "2: Invalid browser option"),
    ("workspace('a')\nworkspace('a')", "2: Duplicate browser workspace"),
    ("window('a')\nwindow('a')", "2: Duplicate browser window"),
    ("window('a')\nwindow('b', {workspace='c'})\nwindow('d')", "2: Undefined browser workspace"),
    ("\nbind('x', 'browser.back', 'current')", "2: Invalid shortcut"),
    (
      "bind('cmd+j', 'browser.back', 'current')\nbind('cmd+j', 'browser.back', 'current')",
      "2: Duplicate shortcut"
    ),
    ("\nbind('cmd+j', 'browser.unknown')", "2: Unknown browser command or invalid arguments"),
  ] {
    #expect(try fault(source) == "config.lua:" + message, "\(source)")
  }
}

/// Everybody can read the error, and a configuration can hold private names.
@Test func aFaultyBrowserConfigurationNeverRepeatsItsValues() throws {
  let secret = "Secret42"
  for source in [
    "option('\(secret)', 1)", "option('mode', '\(secret)')", "option('language', '\(secret)')",
    "option('search_engine', '\(secret)')", "bind('\(secret)', 'browser.back', 'current')",
    "bind('cmd+j', '\(secret)')", "window('a', {workspace='\(secret)'})",
    "window('a', {mode='\(secret)'})", "workspace('\(secret)') workspace('\(secret)')",
    "window('\(secret)') window('\(secret)')", "window('\(secret) ')",
  ] {
    let message = try fault(source)
    #expect(message.hasPrefix("config.lua:1: "), "\(source)")
    #expect(!message.contains(secret), "\(source)")
  }
}

@Test func keyboardBindingsRemainLocalUnlessLuaExplicitlyChoosesGlobalScope() throws {
  #expect(BrowserSettings().localBindings.isEmpty)
  #expect(BrowserSettings().globalBindings.isEmpty)
  try withConfig(
    """
    bind("cmd+w", "browser.tab.close", "current", "current")
    bind({global="cmd+ctrl+alt+1"}, "browser.window.activate", "Development")
    """
  ) { url in
    let config = try BrowserSettings.read(url)
    #expect(
      config.globalBindings == ["cmd+ctrl+alt+1": ["browser.window.activate", "Development"]])
    #expect(config.localBindings == ["cmd+w": ["browser.tab.close", "current", "current"]])
  }
}

@Test func theSameKeyCannotHaveTwoOwnersInOneBrowserConfig() throws {
  for source in [
    "bind('cmd+t','browser.tab.new','current') bind('cmd+t','browser.tab.new','current')",
    "bind({global='alt+cmd+k'},'browser.status') bind('cmd+option+k','browser.status')",
    "bind('cmd+t','desktop.status')", "bind('cmd+t','browser.window.rename','Docs')",
    "bind('cmd+t','browser.tab.open','current','javascript:alert(1)')",
  ] {
    try withConfig(source) { url in
      #expect(throws: CommandError.self) { try BrowserSettings.read(url) }
    }
  }
}

@Test func browserDefaultsApplyRegardlessOfDeclarationOrderAndRespectPerWindowOverrides() throws {
  try withConfig(
    """
    window("Docs")
    window("Work", {mode="content"})
    option("mode", "minimal")
    option("sidebar_width", 240)
    """
  ) { url in
    let config = try BrowserSettings.read(url)
    #expect(config.mode == .minimal)
    #expect(config.sidebarWidth == 240)
    #expect(config.windows.map(\.mode) == [.minimal, .content])
    #expect(config.windows.allSatisfy { $0.restore && !$0.autostart })
  }
  for option in ["option('sidebar_width', 50)", "option('mode','unknown')", "option('other',1)"] {
    try withConfig(option) { url in
      #expect(throws: CommandError.self) { try BrowserSettings.read(url) }
    }
  }
}

@Test func shippedBrowserLuaIsTheOnlySourceOfDefaultKeys() throws {
  let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
    .deletingLastPathComponent().deletingLastPathComponent()
  let config = try BrowserSettings.read(root.appendingPathComponent("Examples/browser.lua"))
  #expect(config.localBindings["cmd+t"] == ["browser.location.show", "current", "new"])
  #expect(config.localBindings["cmd+l"] == ["browser.location.show", "current", "current"])
  #expect(config.globalBindings["cmd+ctrl+alt+1"] == ["browser.window.activate", "Development"])
  #expect(config.windows.first?.name == "Development")
  let missing = try BrowserSettings.read(root.appendingPathComponent(UUID().uuidString))
  #expect(missing == BrowserSettings())
}

@Test func browserPinBindingsAreLocalAndOnlyActiveWhenUncommented() throws {
  let template = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
    .appendingPathComponent("../../Examples/browser.lua")
  let source = try String(contentsOf: template, encoding: .utf8)
  let actions = [
    ["browser.tab.pin", "current", "current", "workspace"],
    ["browser.tab.pin", "current", "current", "window"],
    ["browser.tab.unpin", "current", "current"],
    ["browser.tab.open_start", "current", "current"],
  ]
  let shipped = try BrowserSettings.read(template)
  try withConfig(source.replacingOccurrences(of: "-- bind(", with: "bind(")) { url in
    let enabled = try BrowserSettings.read(url)
    #expect(enabled.globalBindings == shipped.globalBindings)
    for action in actions {
      #expect(!shipped.localBindings.values.contains(action))
      #expect(enabled.localBindings.values.contains(action))
    }
  }
}

@Test(arguments: ["de", "en", "fr", "es", "it"])
func browserLuaAcceptsEachLanguage(_ code: String) throws {
  try withConfig("option('language','\(code)')") { url in
    let config = try BrowserSettings.read(url)
    #expect(config.language?.rawValue == code)
  }
}

@Test func browserUpdateBindingsKeepFeedSelectionOutOfLua() throws {
  try withConfig(#"bind("cmd+u", "browser.update.check")"#) { url in
    let config = try BrowserSettings.read(url)
    #expect(config.localBindings["cmd+u"] == ["browser.update.check"])
  }
  try withConfig(#"bind("cmd+u", "browser.update.check", "https://example.org")"#) { url in
    #expect(throws: CommandError.self) { try BrowserSettings.read(url) }
  }
}
