import Foundation
import HyprBrowserControl
import HyprBrowserKit
import HyprIPC
import Testing

@Test func browserCatalogIncludesOnlyPublicInstructionsAndTheirChoices() throws {
  let request = #"{"jsonrpc":"2.0","id":9,"method":"tools/catalog"}"#
  let response = BrowserCommand.reply(request) { _ in
    Issue.record("Discovery must not access the browser")
    return [:]
  }
  let reply = try Wire.decode(#require(response))
  let result = try #require(reply["result"] as? Message)
  let actions = try #require(result["commands"] as? [Message])
  let pin = try #require(actions.first { $0["name"] as? String == "browser.tab.pin" })
  let fields = try #require(pin["properties"] as? [String: Message])
  #expect(fields["scope"]?["enum"] as? [String] == ["workspace", "window"])
  #expect(result["bundleIdentifier"] as? String == "de.frankhildebrandt.HyprBrowser")
}

private func withController(_ test: (BrowserController) throws -> Void) throws {
  try withDatabase { file in
    try test(BrowserController(store: BrowserStore(file: file)))
  }
}

@Test func activationReturnsTheStableIDAndRequestsFocusExactlyOncePerCall() throws {
  try withController { browser in
    let opened = try browser.execute(["browser.window.activate", "Development"])
    let id = try #require(browser.session.windows.first?.id)
    #expect(opened.message["window"] as? String == id.uuidString)
    #expect(opened.effect == .focus(id))
    let existing = try browser.execute(["browser.window.activate", id.uuidString])
    #expect(existing.effect == .focus(id))
    #expect(browser.session.windows.count == 1)
  }
}

@Test func windowCommandsResolveCurrentWithoutGuessingAndKeepToggleNonDestructive() throws {
  try withController { browser in
    try browser.execute(["browser.window.new"])
    let id = try #require(browser.session.windows.first?.id)
    try browser.execute(["browser.window.rename", "current", "Docs"], current: id)
    let toggled = try browser.execute(["browser.window.toggle", "Docs"])
    #expect(toggled.effect == .toggle(id))
    #expect(throws: CommandError.self) { try browser.execute(["browser.window.close", "current"]) }
    #expect(try browser.session.window(id).isOpen)
    try browser.execute(["browser.window.close", "Docs"])
    #expect(try !browser.session.window(id).isOpen)
    let reopened = try browser.execute(["browser.window.toggle", "Docs"])
    #expect(reopened.effect == .focus(id))
  }
}

@Test func browserStatusListsProfilesAndWindowsWithoutTabContents() throws {
  try withController { browser in
    try browser.execute(["browser.window.activate", "Docs"])
    let created = try browser.execute(["browser.workspace.create", "work"])
    let profile = try #require(created.message["workspace"] as? String)
    try browser.execute(["browser.workspace.switch", "Docs", "work"])
    let status = try browser.execute(["browser.status"]).message
    let profiles = try #require(status["workspaces"] as? [Message])
    #expect(profiles.compactMap { $0["name"] as? String } == ["default", "work"])
    let windows = try #require(status["windows"] as? [Message])
    #expect(windows.first?["workspace"] as? String == profile)
    #expect(windows.first?["count"] as? Int == 0)
    #expect(windows.first?["tabs"] == nil)
    #expect(try Wire.encode(status).contains("Docs"))
  }
}

@Test func tabCommandsKeepSelectionLocalAndCycleByStableID() throws {
  try withController { browser in
    try browser.execute(["browser.window.activate", "Docs"])
    let opened = try browser.execute(["browser.tab.open", "Docs", "swift.org"])
    let first = try #require(opened.message["tab"] as? String)
    let second = try browser.execute(["browser.tab.new", "Docs"])
    let last = try #require(second.message["tab"] as? String)
    try browser.execute(["browser.tab.next", "Docs"])
    #expect(browser.session.windows[0].selection?.uuidString == first)
    try browser.execute(["browser.tab.previous", "Docs"])
    #expect(browser.session.windows[0].selection?.uuidString == last)
    try browser.execute(["browser.tab.select", "Docs", first])
    try browser.execute(["browser.tab.close", "Docs", "current"])
    #expect(browser.session.windows[0].tabs.map(\.id.uuidString) == [last])
    let original = browser.session
    #expect(throws: CommandError.self) {
      try browser.execute(["browser.tab.close", "Docs", first])
    }
    #expect(browser.session == original)
  }
}

@Test func tabListingPagesThroughLargeSessionsWithoutChangingTheSelection() throws {
  try withController { browser in
    try browser.execute(["browser.window.activate", "Docs"])
    for n in 0..<21 { try browser.execute(["browser.tab.open", "Docs", "example.com/\(n)"]) }
    let original = browser.session
    let list = ["browser.tab.list", "Docs"]
    let first = try browser.execute(list + ["0"]).message
    let next = try #require(first["next"] as? Int)
    #expect(next == 20)
    let last = try browser.execute(list + [String(next)]).message
    #expect(last["next"] == nil)
    #expect((last["tabs"] as? [Message])?.first?["address"] as? String == "https://example.com/20")
    #expect(throws: CommandError.self) { try browser.execute(list + ["-1"]) }
    #expect(browser.session == original)
  }
}

@Test func navigationTargetsTheSelectedTabAndReportsANativeAction() throws {
  try withController { browser in
    try browser.execute(["browser.window.activate", "Docs"])
    let window = try #require(browser.session.windows.first?.id)
    try browser.execute(["browser.navigate", "Docs", "swift.org"])
    let id = try #require(browser.session.windows.first?.selection)
    let change = try browser.execute(["browser.navigate", "Docs", "example.com"])
    #expect(change.effect == .navigate(window, id))
    #expect(try browser.session.window(window).tabs.map(\.address) == ["https://example.com"])
    for command in ["back", "forward", "reload", "stop", "address"] {
      let result = try browser.execute(["browser." + command, "Docs"])
      let action = try #require(BrowserCommand(rawValue: "browser." + command))
      #expect(result.effect == .native(window, action))
    }
    #expect(try browser.execute(["browser.config.reload"]).effect == .reloadConfig)
    #expect(try browser.execute(["browser.quit"]).effect == .quit)
  }
}

@Test func browserRPCRejectsDesktopMethodsAndValidatesBeforeApplyingEffects() throws {
  try withController { browser in
    let desktop = #"{"jsonrpc":"2.0","id":1,"method":"desktop.status"}"#
    let invalid =
      #"{"jsonrpc":"2.0","id":2,"method":"browser.tab.open","params":{"window":"Docs","address":"file:///tmp/secret"}}"#
    let activate =
      #"{"jsonrpc":"2.0","id":3,"method":"browser.window.activate","params":{"window":"Docs"}}"#
    var effects: [BrowserEffect] = []
    let replies = [desktop, invalid, activate].map { line in
      BrowserCommand.reply(line) { args in
        let result = try browser.execute(args)
        effects.append(result.effect)
        return result.message
      }
    }
    #expect(replies[0]?.contains("-32601") == true)
    #expect(replies[1]?.contains("-32602") == true)
    let id = try #require(browser.session.windows.first?.id)
    #expect(replies[2]?.contains(id.uuidString) == true)
    #expect(effects == [.focus(id)])
  }
}

@Test func malformedBrowserParametersNeverDispatchCommands() throws {
  let requests = [
    #"{"jsonrpc":"2.0","id":1,"method":"browser.quit","params":[1]}"#,
    #"{"jsonrpc":"2.0","id":2,"method":"browser.window.activate","params":{"window":true}}"#,
    #"{"jsonrpc":"2.0","id":3,"method":"browser.window.activate","params":{"window":10}}"#,
  ]
  var seen = 0
  for line in requests {
    let reply = BrowserCommand.reply(line) { _ in
      seen += 1
      return [:]
    }
    #expect(reply?.contains("-32602") == true)
  }
  #expect(seen == 0)
}

@Test func aPerWindowModeSurvivesRestartUntilExplicitlyResetToLua() throws {
  try withDatabase { file in
    let browser = try BrowserController(store: BrowserStore(file: file))
    try browser.execute(["browser.window.activate", "Docs"])
    try browser.execute(["browser.window.activate", "Other"])
    try browser.execute(["browser.window.mode", "Docs", "content"])
    let restarted = try BrowserController(store: BrowserStore(file: file))
    #expect(restarted.session.windows[0].preferredMode == .content)
    #expect(restarted.session.windows[1].preferredMode == nil)
    #expect(throws: CommandError.self) {
      try restarted.execute(["browser.window.mode", "Docs", "invalid"])
    }
    try restarted.execute(["browser.window.mode", "Docs", "configured"])
    #expect(restarted.session.windows[0].preferredMode == nil)
  }
}

@Test func editingActionsTargetAnActiveWindowAndDoNotExposeArbitrarySelectors() throws {
  try withController { browser in
    try browser.execute(["browser.window.activate", "Docs"])
    let window = try #require(browser.session.windows.first?.id)
    for action in ["copy", "cut", "paste", "undo", "redo", "select_all"] {
      let args = ["browser.edit", "current", action]
      #expect(try browser.execute(args, current: window).effect == .edit(window, action))
    }
    #expect(throws: CommandError.self) {
      try browser.execute(["browser.edit", "Docs", "paste"])
    }
    #expect(throws: CommandError.self) {
      try browser.execute(["browser.edit", "current", "terminate:"], current: window)
    }
  }
}
