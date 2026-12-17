import Foundation
import HyprBrowserKit
import Testing

@Test func activatingANamedWindowTwiceKeepsItsIdentity() throws {
  var session = BrowserSession()
  let first = try session.activate("Development")
  let second = try session.activate("Development")
  #expect(first == second)
  #expect(session.windows.map(\.name) == ["Development"])
}

@Test func twoWindowsShareAProfileButOwnDifferentTabs() throws {
  var session = BrowserSession()
  let development = try session.activate("Development")
  let docs = try session.activate("Docs")
  let tab = try session.open("https://swift.org", in: development)
  let first = try session.window(development)
  let second = try session.window(docs)
  #expect(first.workspace == second.workspace)
  #expect(first.tabs.map(\.id) == [tab])
  #expect(first.selection == tab)
  #expect(second.tabs.isEmpty)
  #expect(second.selection == nil)
}

@Test func switchingWorkspacesRestoresOnlyThatWindowsSelection() throws {
  var session = BrowserSession()
  let development = try session.activate("Development")
  let docs = try session.activate("Docs")
  let work = try session.createWorkspace("work")
  let original = try session.open("https://swift.org", in: development)
  try session.switchWorkspace("work", in: development)
  #expect(try session.window(development).tabs.isEmpty)
  let workTab = try session.open("https://example.org", in: development)
  #expect(try session.window(development).workspace == work)
  #expect(try session.window(docs).workspace != work)
  try session.switchWorkspace("default", in: development)
  #expect(try session.window(development).selection == original)
  try session.switchWorkspace("work", in: development)
  #expect(try session.window(development).selection == workTab)
}

@Test func workspaceNamesAreUniqueAndUnambiguous() throws {
  var session = BrowserSession()
  let initial = session
  for name in ["default", "", " work", "two\nlines", UUID().uuidString] {
    #expect(throws: (any Error).self) { try session.createWorkspace(name) }
  }
  #expect(session == initial)
}

@Test func closingAndRenamingANamedWindowKeepsItsSession() throws {
  var session = BrowserSession()
  let id = try session.activate("Work")
  let tab = try session.open("https://example.com", in: id)
  try session.rename(id, to: "Development")
  try session.close(id)
  #expect(try !session.window(id).isOpen)
  #expect(try session.activate("Development") == id)
  #expect(try session.window(id).isOpen)
  #expect(try session.window(id).selection == tab)
}

@Test func renamingNeverStealsAWindowOrReservesAnIdentifier() throws {
  var session = BrowserSession()
  let first = try session.activate("Work")
  try session.activate("Docs")
  let original = session
  for name in ["Docs", "", " Work", "current", UUID().uuidString] {
    #expect(throws: (any Error).self) { try session.rename(first, to: name) }
  }
  #expect(session == original)
}

@Test func activatingAnIdentifierNeverCreatesADifferentWindow() throws {
  var session = BrowserSession()
  let id = try session.activate("Work")
  try session.close(id)
  #expect(try session.activate(id.uuidString) == id)
  #expect(throws: (any Error).self) { try session.activate(UUID().uuidString) }
  #expect(throws: (any Error).self) { try session.activate("current") }
  #expect(session.windows.count == 1)
}

@Test func unnamedWindowsHaveSeparateLifetimes() throws {
  var session = BrowserSession()
  let first = session.newWindow()
  let second = session.newWindow()
  #expect(first != second)
  #expect(try session.window(first).name == nil)
  try session.close(first)
  #expect(session.windows.map(\.id) == [second])
}

@Test func closedWindowsRefuseEditsUntilExplicitlyReopened() throws {
  var session = BrowserSession()
  try session.createWorkspace("private")
  let id = try session.activate("Work")
  let tab = try session.open("https://swift.org", in: id)
  try session.close(id)
  let original = session
  #expect(throws: (any Error).self) { try session.open("https://example.com", in: id) }
  #expect(throws: (any Error).self) { try session.closeTab(tab, in: id) }
  #expect(throws: (any Error).self) { try session.switchWorkspace("private", in: id) }
  #expect(session == original)
}
