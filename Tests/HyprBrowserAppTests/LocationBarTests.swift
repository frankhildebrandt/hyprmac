import Foundation
import HyprBrowserApp
import HyprBrowserKit
import Testing

@Test @MainActor func theLocationBarOnlyCommitsTheLastConfirmedInput() throws {
  var session = BrowserSession()
  let id = session.newWindow()
  try session.open("https://swift.org", in: id)
  var calls: [[String]] = []
  let scene = BrowserScene(
    window: try session.window(id), settings: BrowserSettings(), profiles: session.workspaces
  ) { calls.append($0) }
  scene.showLocation(.current)
  #expect(scene.location?.input == "https://swift.org")
  scene.location?.input = "unfinished"
  scene.showLocation(nil)
  #expect(scene.location == nil)
  scene.showLocation(.new)
  #expect(scene.location?.input == "")
  scene.location?.input = "swift concurrency"
  #expect(calls.isEmpty)
  scene.submitLocation()
  #expect(calls == [["browser.location.open", id.uuidString, "new", "swift concurrency"]])
  #expect(scene.location == nil)
}

@Test @MainActor func onlyTabsFromTheCurrentWindowAndProfileCanBeChosenAsLocalMatches() throws {
  var session = BrowserSession()
  let other = session.newWindow()
  try session.open("https://swift.org/other", in: other)
  let id = session.newWindow()
  try session.open("https://swift.org/private", in: id)
  try session.createWorkspace("work")
  try session.switchWorkspace("work", in: id)
  let first = try session.open("https://example.org", in: id)
  try session.pageChanged(first, in: id, address: "https://example.org", title: "Learn Swift")
  let second = try session.open("https://swift.org/docs", in: id)
  var calls: [[String]] = []
  let scene = BrowserScene(
    window: try session.window(id), settings: BrowserSettings(), profiles: session.workspaces
  ) { calls.append($0) }
  scene.showLocation(.new)
  scene.location?.input = "swift"
  #expect(scene.locationMatches.map(\.id) == [first, second])
  scene.moveLocation(by: -1)
  #expect(scene.location?.selection == second)
  scene.location?.input = "learn"
  #expect(scene.location?.selection == nil)
  scene.moveLocation(by: 1)
  #expect(calls.isEmpty)
  scene.submitLocation()
  #expect(calls == [["browser.tab.select", id.uuidString, first.uuidString]])
  #expect(scene.location == nil)
}

@Test @MainActor func theLocationDraftNeverFollowsATabOrProfileChange() throws {
  var session = BrowserSession()
  let id = session.newWindow()
  try session.createWorkspace("private")
  let scene = BrowserScene(
    window: try session.window(id), settings: BrowserSettings(), profiles: session.workspaces
  ) { _ in Issue.record("An old draft must not navigate") }
  scene.showLocation(.new)
  scene.location?.input = "sensitive"
  try session.switchWorkspace("private", in: id)
  try scene.update(
    window: session.window(id), settings: BrowserSettings(), profiles: session.workspaces)
  #expect(scene.location == nil)
  scene.submitLocation()
  scene.showLocation(.current)
  scene.location?.input = "another draft"
  try session.open("https://swift.org", in: id)
  try scene.update(
    window: session.window(id), settings: BrowserSettings(), profiles: session.workspaces)
  #expect(scene.location == nil)
}

@Test @MainActor func offlineThreadQueriesNeverSelectTabsOrStartSearches() throws {
  var session = BrowserSession()
  let id = session.newWindow()
  try session.open("https://example.org/@t3", in: id)
  var calls: [[String]] = []
  let scene = BrowserScene(
    window: try session.window(id), settings: BrowserSettings(), profiles: session.workspaces
  ) { calls.append($0) }
  for input in ["@t3", " @T3 private", "@t3 https://example.org"] {
    scene.showLocation(.new)
    scene.location?.input = input
    #expect(scene.locationMatches.isEmpty)
    scene.moveLocation(by: 1)
    scene.submitLocation()
    #expect(scene.location != nil)
    scene.showLocation(nil)
  }
  #expect(calls.isEmpty)
}

@Test @MainActor func threadSearchSignInRequiresAnExplicitActionInTheOriginalDraft() throws {
  var session = BrowserSession()
  let id = session.newWindow()
  try session.createWorkspace("other")
  var calls: [[String]] = []
  let scene = BrowserScene(
    window: try session.window(id), settings: BrowserSettings(), profiles: session.workspaces
  ) { calls.append($0) }
  scene.showLocation(.new)
  scene.location?.input = "@t3"
  let entry = try #require(scene.location)
  let endpoint = "https://server.example/mcp"
  scene.connectForSearch(endpoint, from: entry.id)
  try session.switchWorkspace("other", in: id)
  try scene.update(
    window: session.window(id), settings: BrowserSettings(), profiles: session.workspaces)
  scene.showLocation(.new)
  scene.location?.input = "@t3"
  scene.connectForSearch(endpoint, from: entry.id)
  #expect(calls == [["browser.t3.connect", id.uuidString, endpoint]])
}
