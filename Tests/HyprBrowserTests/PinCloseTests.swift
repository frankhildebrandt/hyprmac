import Foundation
import HyprBrowserKit
import HyprIPC
import Testing

@Test(arguments: ["workspace", "window"])
func closingTheLastPinResetsItsAddressAndLeavesItUnselectedAfterRestart(_ scope: String) throws {
  try withDatabase { file in
    let browser = try BrowserController(store: BrowserStore(file: file))
    try browser.execute(["browser.window.new"])
    let window = try #require(browser.session.windows.first?.id)
    try browser.execute(["browser.tab.open", "current", "swift.org"], current: window)
    let id = try #require(browser.session.windows[0].selection)
    try browser.execute(["browser.tab.pin", "current", "current", scope], current: window)
    try browser.recordPage(id, in: window, address: "swift.org/docs", title: "Learn")
    try browser.execute(["browser.tab.close", "current", "current"], current: window)
    let restored = try BrowserStore(file: file).session.window(window)
    #expect(restored.isOpen)
    #expect(restored.selection == nil)
    #expect(restored.tabs.map(\.id) == [id])
    #expect(restored.tabs.first?.pin?.scope.rawValue == scope)
    #expect(restored.tabs.first?.address == "https://swift.org")
    #expect(restored.tabs.first?.title == "")
  }
}

@Test func closingTheLastNormalTabDoesNotWakeOrDiscardAnUnloadedPin() throws {
  try withDatabase { file in
    let browser = try BrowserController(store: BrowserStore(file: file))
    try browser.execute(["browser.window.activate", "Docs"])
    try browser.execute(["browser.tab.open", "Docs", "swift.org"])
    let pin = try #require(browser.session.windows[0].selection)
    try browser.execute(["browser.tab.pin", "Docs", "current", "workspace"])
    try browser.execute(["browser.tab.new", "Docs"])
    try browser.execute(["browser.tab.close", "Docs", pin.uuidString])
    try browser.execute(["browser.tab.close", "Docs", "current"])
    try browser.execute(["browser.tab.close", "Docs", "current"])
    let window = try BrowserStore(file: file).session.windows[0]
    #expect(window.isOpen)
    #expect(window.selection == nil)
    #expect(window.tabs.map(\.id) == [pin])
    #expect(window.tabs.first?.pin?.isUnloaded == true)
  }
}

@Test func unpinningTheOnlySleepingTabReturnsASelectableNormalTabToItsOwner() throws {
  try withDatabase { file in
    let store = try BrowserStore(file: file)
    let (window, pin) = try store.update { session in
      let window = session.newWindow()
      let pin = try session.open("swift.org", in: window)
      try session.pin(pin, in: window, scope: .window)
      try session.closeTab(pin, in: window)
      try session.createWorkspace("private")
      try session.switchWorkspace("private", in: window)
      try session.unpin(pin, in: window)
      return (window, pin)
    }
    var restored = try BrowserStore(file: file).session
    #expect(try restored.window(window).tabs.isEmpty)
    try restored.switchWorkspace("default", in: window)
    #expect(try restored.window(window).selection == pin)
    #expect(try restored.window(window).tabs.first?.pin == nil)
  }
}

@Test func aLatePageChangeCannotReplaceTheStartOfAClosedPin() throws {
  var session = BrowserSession()
  let window = session.newWindow()
  let pin = try session.open("swift.org", in: window)
  try session.pin(pin, in: window, scope: .window)
  try session.closeTab(pin, in: window)
  let original = session
  try session.pageChanged(pin, in: window, address: "swift.org/late", title: "Late")
  #expect(try session.window(window).tabs.first?.address == "https://swift.org")
  #expect(session == original)
}

@Test(arguments: [false, true])
func closingAnUnnamedWindowCountsPinsByOwnershipEvenWhenVisibleElsewhere(_ foreign: Bool) throws {
  try withDatabase { file in
    let browser = try BrowserController(store: BrowserStore(file: file))
    try browser.execute(["browser.window.new"])
    let window = browser.session.windows[0].id.uuidString
    try browser.execute(["browser.tab.open", window, "swift.org"])
    try browser.execute(["browser.tab.pin", window, "current", "window"])
    if foreign {
      try browser.execute(["browser.workspace.create", "work"])
      try browser.execute(["browser.workspace.switch", window, "work"])
    }
    let before = browser.session
    let result = try browser.execute(["browser.window.close", window])
    #expect(result.message["confirmationRequired"] as? Bool == true)
    #expect(result.message["otherTabs"] as? Int == (foreign ? 1 : 0))
    #expect(result.message["pins"] as? Int == 1)
    #expect(try BrowserStore(file: file).session == before)
    let request = try #require(result.message["request"] as? String)
    try browser.execute(["browser.window.resolve_close", request, "cancel"])
    #expect(browser.session == before)
  }
}

@Test func changingPinScopeInvalidatesAnOutstandingDiscardRequest() throws {
  try withDatabase { file in
    let browser = try BrowserController(store: BrowserStore(file: file))
    try browser.execute(["browser.window.new"])
    let window = browser.session.windows[0].id.uuidString
    try browser.execute(["browser.tab.open", window, "swift.org"])
    try browser.execute(["browser.tab.pin", window, "current", "workspace"])
    let result = try browser.execute(["browser.window.close", window])
    let request = try #require(result.message["request"] as? String)
    try browser.execute(["browser.tab.pin", window, "current", "window"])
    #expect(throws: CommandError.self) {
      try browser.execute(["browser.window.resolve_close", request, "discard"])
    }
    #expect(browser.session.windows.count == 1)
  }
}

@Test func closingANormalTabUsesTheNextVisibleNeighborAfterPinning() throws {
  var session = BrowserSession()
  let window = session.newWindow()
  let first = try session.open("one.example", in: window)
  let pin = try session.open("swift.org", in: window)
  let last = try session.open("two.example", in: window)
  try session.pin(pin, in: window, scope: .workspace)
  try session.select(first, in: window)
  try session.closeTab(first, in: window)
  #expect(try session.window(window).selection == last)
  try session.closeTab(last, in: window)
  #expect(try session.window(window).selection == pin)
}
