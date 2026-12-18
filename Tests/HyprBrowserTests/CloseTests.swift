import Foundation
import HyprBrowserKit
import HyprIPC
import Testing

@Test func closingTheLastTabClosesTheWindowAndKeepsOtherNamedProfileTabs() throws {
  try withDatabase { file in
    let browser = try BrowserController(store: BrowserStore(file: file))
    try browser.execute(["browser.window.activate", "Docs"])
    let id = try #require(browser.session.windows.first?.id)
    try browser.execute(["browser.tab.open", "Docs", "swift.org"])
    try browser.execute(["browser.workspace.create", "work"])
    try browser.execute(["browser.workspace.switch", "Docs", "work"])
    try browser.execute(["browser.tab.open", "Docs", "example.org"])
    try browser.execute(["browser.tab.open", "Docs", "example.com"])
    let close = ["browser.tab.close", "current", "current"]
    try browser.execute(close, current: id)
    #expect(try browser.session.window(id).isOpen)
    #expect(try browser.session.window(id).tabs.count == 1)
    try browser.execute(close, current: id)
    let stored = try BrowserStore(file: file).session.window(id)
    #expect(!stored.isOpen)
    #expect(stored.tabs.isEmpty)
    try browser.execute(["browser.window.activate", "Docs"])
    try browser.execute(["browser.workspace.switch", "Docs", "default"])
    #expect(try browser.session.window(id).tabs.map(\.address) == ["https://swift.org"])
  }
}

@Test func closeCurrentOnAnEmptyWindowClosesItButAnUnknownTabNeverDoes() throws {
  try withDatabase { file in
    let browser = try BrowserController(store: BrowserStore(file: file))
    try browser.execute(["browser.window.new"])
    let id = try #require(browser.session.windows.first?.id)
    #expect(throws: CommandError.self) {
      try browser.execute(["browser.tab.close", "current", UUID().uuidString], current: id)
    }
    #expect(try browser.session.window(id).isOpen)
    try browser.execute(["browser.tab.close", "current", "current"], current: id)
    #expect(browser.session.windows.isEmpty)
  }
}

private func withUnnamedProfiles(_ test: (BrowserController, UUID, URL) throws -> Void) throws {
  try withDatabase { file in
    let browser = try BrowserController(store: BrowserStore(file: file))
    try browser.execute(["browser.window.new"])
    let id = try #require(browser.session.windows.first?.id)
    try browser.execute(["browser.tab.open", id.uuidString, "swift.org"])
    try browser.execute(["browser.workspace.create", "work"])
    try browser.execute(["browser.workspace.switch", id.uuidString, "work"])
    try browser.execute(["browser.tab.open", id.uuidString, "example.org"])
    try test(browser, id, file)
  }
}

@Test(arguments: [
  ["browser.tab.close", "current", "current"], ["browser.window.close", "current"],
])
func closingAnUnnamedWindowWithOtherProfileTabsRequiresConfirmation(_ command: [String]) throws {
  try withUnnamedProfiles { browser, id, file in
    let before = browser.session
    let result = try browser.execute(command, current: id)
    #expect(result.message["confirmationRequired"] as? Bool == true)
    #expect(result.message["otherTabs"] as? Int == 1)
    #expect(result.message["window"] as? String == id.uuidString)
    #expect(browser.session == before)
    #expect(try BrowserStore(file: file).session == before)
  }
}

@Test func closeConfirmationIsSingleUseAndCanBeCancelledWithoutLosingAnyTabs() throws {
  try withUnnamedProfiles { browser, id, file in
    let close = ["browser.tab.close", "current", "current"]
    let respond = "browser.window.resolve_close"
    let before = browser.session
    let question = try browser.execute(close, current: id)
    let request = try #require(question.message["request"] as? String)
    #expect(throws: CommandError.self) { try browser.execute([respond, request, "maybe"]) }
    try browser.execute([respond, request, "cancel"])
    #expect(browser.session == before)
    #expect(throws: CommandError.self) { try browser.execute([respond, request, "discard"]) }
    let retry = try browser.execute(close, current: id)
    let fresh = try #require(retry.message["request"] as? String)
    #expect(fresh != request)
    try browser.execute([respond, fresh, "discard"])
    #expect(browser.session.windows.isEmpty)
    #expect(try BrowserStore(file: file).session.windows.isEmpty)
    #expect(throws: CommandError.self) { try browser.execute([respond, fresh, "discard"]) }
  }
}

@Test(arguments: [
  ["browser.tab.open", "current", "swift.org/new"],
  ["browser.workspace.switch", "current", "default"],
  ["browser.window.rename", "current", "Saved"],
])
func aPendingCloseCannotDiscardAChangedWindow(_ change: [String]) throws {
  try withUnnamedProfiles { browser, id, _ in
    let question = try browser.execute(["browser.tab.close", "current", "current"], current: id)
    let request = try #require(question.message["request"] as? String)
    try browser.execute(change, current: id)
    let modified = browser.session
    #expect(throws: CommandError.self) {
      try browser.execute(["browser.window.resolve_close", request, "discard"])
    }
    #expect(browser.session == modified)
  }
}

@Test func repeatedCloseCommandsKeepOnePendingDecisionPerWindow() throws {
  try withUnnamedProfiles { browser, id, _ in
    let before = browser.session
    let first = try browser.execute(["browser.tab.close", "current", "current"], current: id)
    let request = try #require(first.message["request"] as? String)
    let repeated = try browser.execute(["browser.window.close", id.uuidString])
    #expect(repeated.message["request"] as? String == request)
    #expect(browser.session == before)
    try browser.execute(["browser.window.resolve_close", request, "cancel"])
    #expect(browser.session == before)
  }
}
