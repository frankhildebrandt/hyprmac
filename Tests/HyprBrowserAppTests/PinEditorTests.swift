import HyprBrowserApp
import HyprBrowserKit
import Testing

@Test @MainActor func thePinEditorUpdatesTheChosenBackgroundPinWithoutSelectingIt() throws {
  var session = BrowserSession()
  let window = session.newWindow()
  let id = try session.open("swift.org", in: window)
  try session.pin(id, in: window, scope: .window)
  try session.open("example.com", in: window)
  var calls: [[String]] = []
  let scene = BrowserScene(
    window: try session.window(window), settings: BrowserSettings(), profiles: session.workspaces
  ) { calls.append($0) }
  scene.editPin(try #require(scene.matches.first))
  #expect(scene.pinEntry?.start == "https://swift.org")
  scene.pinEntry?.start = "swift.org/docs"
  scene.pinEntry?.name = "Doku"
  scene.pinEntry?.icon = "📚"
  scene.submitPin()
  #expect(
    calls == [
      [
        "browser.tab.configure_pin", window.uuidString, id.uuidString, "swift.org/docs", "Doku",
        "📚",
      ]
    ])
  #expect(scene.pinEntry == nil)
}

@Test @MainActor func thePinEditorKeepsInvalidInputLocalAndNeverReplacesALiveSite() throws {
  var session = BrowserSession()
  let window = session.newWindow()
  let id = try session.open("swift.org", in: window)
  try session.pin(id, in: window, scope: .workspace)
  let scene = BrowserScene(
    window: try session.window(window), settings: BrowserSettings(), profiles: session.workspaces
  ) { _ in Issue.record("An invalid draft must remain local") }
  let tab = try #require(scene.matches.first)
  for start in ["file:///tmp/secret", "about:blank", "other.example"] {
    scene.editPin(tab)
    scene.pinEntry?.start = start
    scene.submitPin()
    #expect(scene.pinEntry?.start == start)
  }
  scene.editPin(tab)
  scene.pinEntry?.icon = "https://example.com/icons"
  scene.submitPin()
  #expect(scene.pinEntry != nil)
}

@Test(arguments: ["profile", "selection", "unpin", "scope", "location", "naming", "address"])
@MainActor func aPinDraftCannotFollowAnotherTargetOrSurviveACompetingEditor(_ change: String) throws
{
  var session = BrowserSession()
  let window = session.newWindow()
  let id = try session.open("swift.org", in: window)
  try session.pin(id, in: window, scope: .window)
  let scene = BrowserScene(
    window: try session.window(window), settings: BrowserSettings(), profiles: session.workspaces
  ) { _ in Issue.record("The stale pin draft must not be sent") }
  scene.editPin(try #require(scene.matches.first))
  scene.pinEntry?.name = "Not saved"
  try session.pageChanged(id, in: window, address: "swift.org/docs", title: "Learn")
  try scene.update(
    window: session.window(window), settings: BrowserSettings(), profiles: session.workspaces)
  #expect(scene.pinEntry?.name == "Not saved")
  switch change {
  case "profile":
    try session.createWorkspace("private")
    try session.switchWorkspace("private", in: window)
    try session.select(id, in: window)
  case "selection": try session.open("example.com", in: window)
  case "unpin": try session.unpin(id, in: window)
  case "scope": try session.pin(id, in: window, scope: .workspace)
  case "location": scene.showLocation(.new)
  case "naming": scene.beginNaming(.window)
  default: scene.focusAddress()
  }
  try scene.update(
    window: session.window(window), settings: BrowserSettings(), profiles: session.workspaces)
  #expect(scene.pinEntry == nil)
  scene.submitPin()
}

@Test @MainActor func thePinEditorIgnoresAStaleMenuItemFromAnotherProfileOrWindow() throws {
  var session = BrowserSession()
  let window = session.newWindow()
  let pin = try session.open("private.example/home", in: window)
  try session.pin(pin, in: window, scope: .workspace)
  let hidden = try #require(try session.window(window).tabs.first)
  try session.createWorkspace("other")
  try session.switchWorkspace("other", in: window)
  let another = session.newWindow()
  let otherPin = try session.open("other.example", in: another)
  try session.pin(otherPin, in: another, scope: .window)
  let foreign = try #require(try session.window(another).tabs.first)
  let scene = BrowserScene(
    window: try session.window(window), settings: BrowserSettings(), profiles: session.workspaces
  ) { _ in Issue.record("The hidden pin must remain untouched") }
  for tab in [hidden, foreign] {
    scene.editPin(tab)
    #expect(scene.pinEntry == nil)
  }
}
