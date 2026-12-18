import Foundation
import HyprBrowserKit
import HyprIPC
import Testing

@Test func aWorkspacePinKeepsOneTabInOneProfileOfOneWindow() throws {
  try withDatabase { file in
    let browser = try BrowserController(store: BrowserStore(file: file))
    try browser.execute(["browser.window.activate", "Docs"])
    try browser.execute(["browser.window.activate", "Other"])
    let opened = try browser.execute(["browser.tab.open", "Docs", "swift.org"])
    let id = try #require(opened.message["tab"] as? String)
    try browser.execute(["browser.tab.pin", "Docs", "current", "workspace"])
    let list = try browser.execute(["browser.tab.list", "Docs", "0"])
    let rows = try #require(list.message["tabs"] as? [Message])
    #expect(rows.compactMap { $0["id"] as? String } == [id])
    let pin = try #require(rows.first?["pin"] as? Message)
    #expect(pin["scope"] as? String == "workspace")
    #expect(pin["workspace"] as? String == browser.session.workspaces[0].id.uuidString)
    #expect(pin["start"] as? String == "https://swift.org")
    #expect(browser.session.windows[1].tabs.isEmpty)
    try browser.execute(["browser.workspace.create", "work"])
    try browser.execute(["browser.workspace.switch", "Docs", "work"])
    #expect(browser.session.windows[0].tabs.isEmpty)
  }
}

@Test func aWindowPinCanBeSelectedEvenInAnEmptyProfileWithoutMovingItsTab() throws {
  var session = BrowserSession()
  let docs = try session.activate("Docs")
  let other = try session.activate("Other")
  let pin = try session.open("swift.org", in: docs)
  let local = try session.open("local.example", in: docs)
  try session.pin(pin, in: docs, scope: .window)
  let work = try session.createWorkspace("work")
  try session.switchWorkspace("work", in: docs)
  #expect(try session.window(docs).tabs.map(\.id) == [pin])
  try session.select(pin, in: docs)
  #expect(try session.window(docs).workspace == work)
  #expect(try session.window(docs).selection == pin)
  #expect(try session.window(docs).tabs.first?.pin?.workspace == session.workspaces[0].id)
  try session.switchWorkspace("default", in: docs)
  #expect(try session.window(docs).tabs.map(\.id) == [pin, local])
  #expect(try session.window(docs).selection == local)
  try session.switchWorkspace("work", in: docs)
  #expect(try session.window(docs).selection == pin)
  #expect(try session.window(other).tabs.isEmpty)
  #expect(throws: CommandError.self) { try session.select(pin, in: other) }
}

@Test func makingAWindowPinLocalAgainRestoresThePreviousSelectionOfEveryOtherProfile() throws {
  var session = BrowserSession()
  let window = session.newWindow()
  let origin = try session.window(window).workspace
  let pin = try session.open("swift.org", in: window)
  try session.pin(pin, in: window, scope: .window)
  try session.pageChanged(pin, in: window, address: "swift.org/docs", title: "Learn")
  for name in ["work", "private"] {
    try session.createWorkspace(name)
    try session.switchWorkspace(name, in: window)
    try session.open("first.example", in: window)
    let selected = try session.open("selected.example", in: window)
    try session.open("last.example", in: window)
    try session.select(selected, in: window)
    try session.select(pin, in: window)
  }
  try session.pin(pin, in: window, scope: .workspace)
  for name in ["private", "work"] {
    try session.switchWorkspace(name, in: window)
    let current = try session.window(window)
    #expect(
      current.tabs.map(\.address) == [
        "https://first.example", "https://selected.example", "https://last.example",
      ])
    #expect(current.selection == current.tabs[1].id)
  }
  try session.switchWorkspace("default", in: window)
  let tab = try #require(try session.window(window).tabs.first)
  #expect(tab.id == pin)
  #expect(tab.address == "https://swift.org/docs")
  #expect(tab.pin?.start == "https://swift.org")
  #expect(tab.pin?.workspace == origin)
  #expect(tab.pin?.scope == .workspace)
}

@Test func unpinningFromAnotherProfileLeavesTheNavigatedTabOnlyInItsOriginalGroup() throws {
  try withDatabase { file in
    let browser = try BrowserController(store: BrowserStore(file: file))
    try browser.execute(["browser.window.activate", "Docs"])
    try browser.execute(["browser.tab.open", "Docs", "swift.org"])
    let pin = try #require(browser.session.windows[0].selection)
    try browser.execute(["browser.tab.pin", "Docs", "current", "window"])
    try browser.execute(["browser.navigate", "Docs", "swift.org/docs"])
    try browser.execute(["browser.workspace.create", "work"])
    try browser.execute(["browser.workspace.switch", "Docs", "work"])
    try browser.execute(["browser.tab.select", "Docs", pin.uuidString])
    try browser.execute(["browser.tab.unpin", "Docs", "current"])
    #expect(browser.session.windows[0].tabs.isEmpty)
    #expect(browser.session.windows[0].selection == nil)
    #expect(throws: CommandError.self) {
      try browser.execute(["browser.tab.pin", "Docs", pin.uuidString, "window"])
    }
    try browser.execute(["browser.workspace.switch", "Docs", "default"])
    let restored = try BrowserStore(file: file).session.windows[0]
    #expect(restored.tabs.map(\.id) == [pin])
    #expect(restored.tabs.first?.pin == nil)
    #expect(restored.tabs.first?.address == "https://swift.org/docs")
  }
}

@Test func tabCyclingFollowsTheSamePinOrderAsThePaginatedList() throws {
  try withDatabase { file in
    let store = try BrowserStore(file: file)
    let (shared, local, first, last) = try store.update { session in
      let window = try session.activate("Docs")
      let shared = try session.open("swift.org", in: window)
      try session.pin(shared, in: window, scope: .window)
      try session.createWorkspace("work")
      try session.switchWorkspace("work", in: window)
      let first = try session.open("first.example", in: window)
      for n in 1...997 { try session.open("example.com/\(n)", in: window) }
      let local = try session.open("local.example", in: window)
      try session.pin(local, in: window, scope: .workspace)
      let last = try session.open("last.example", in: window)
      return (shared, local, first, last)
    }
    let browser = BrowserController(store: store)
    let page = try browser.execute(["browser.tab.list", "Docs", "0"]).message
    let rows = try #require(page["tabs"] as? [Message])
    #expect(page["total"] as? Int == 1001)
    #expect(page["next"] as? Int == 20)
    #expect(
      rows.prefix(3).compactMap { $0["id"] as? String } == [shared, local, first].map(\.uuidString))
    for expected in [shared, local, first] {
      try browser.execute(["browser.tab.next", "Docs"])
      #expect(browser.session.windows[0].selection == expected)
    }
    try browser.execute(["browser.tab.select", "Docs", shared.uuidString])
    try browser.execute(["browser.tab.previous", "Docs"])
    #expect(browser.session.windows[0].selection == last)
  }
}

@Test(arguments: ["next", "previous"])
func switchingTabsCanReachPinsFromAnEmptyProfileWithoutAutomaticSelection(_ step: String) throws {
  try withDatabase { file in
    let store = try BrowserStore(file: file)
    let (one, two) = try store.update { session in
      let window = try session.activate("Docs")
      let first = try session.open("one.example", in: window)
      let last = try session.open("two.example", in: window)
      try session.pin(first, in: window, scope: .window)
      try session.pin(last, in: window, scope: .window)
      try session.createWorkspace("work")
      try session.switchWorkspace("work", in: window)
      return (first, last)
    }
    let browser = BrowserController(store: store)
    #expect(browser.session.windows[0].selection == nil)
    try browser.execute(["browser.tab." + step, "Docs"])
    #expect(browser.session.windows[0].selection == (step == "next" ? one : two))
  }
}

@Test func pinningRequiresAWebAddress() throws {
  try withDatabase { file in
    let browser = try BrowserController(store: BrowserStore(file: file))
    try browser.execute(["browser.window.activate", "Docs"])
    try browser.execute(["browser.tab.new", "Docs"])
    let original = browser.session
    for scope in ["workspace", "window"] {
      #expect(throws: CommandError.self) {
        try browser.execute(["browser.tab.pin", "Docs", "current", scope])
      }
    }
    #expect(browser.session == original)
  }
}
