import Foundation
import HyprBrowserApp
import HyprBrowserControl
import HyprBrowserKit
import HyprIPC
import HyprT3
import Testing

private let link = "t3-thread://v2/environment/thread"

@Test @MainActor func t3NativeViewsNeverCreateAWebPage() throws {
  let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
  defer { try? FileManager.default.removeItem(at: file) }
  let browser = try BrowserController(store: BrowserStore(file: file))
  try browser.execute(["browser.window.activate", "Docs"])
  try browser.execute(["browser.t3.open", "Docs", "tab", link])
  let pool = PagePool(makeStore: { $0 }, makePage: { request, _ in request })
  #expect(pool.page(for: browser.session.windows[0]) == nil)
  for target in [Navigation.Target.main, .subframe, .newWindow] {
    #expect(Navigation.route(URL(string: link), target: target, isLink: true) == .cancel)
  }
}

@Test @MainActor func t3LocationOffersAnExplicitWindowAndNeverSubmitsBrokenLinks() {
  var session = BrowserSession()
  let window = session.newWindow()
  var commands: [[String]] = []
  let scene = BrowserScene(
    window: session.windows[0], settings: BrowserSettings(), profiles: session.workspaces
  ) {
    commands.append($0)
  }
  scene.showLocation(.new)
  scene.location?.input = link + "/.."
  scene.submitLocation()
  #expect(commands.isEmpty)
  scene.location?.input = link
  scene.submitLocation(dedicated: true)
  scene.address = link
  scene.submitAddress()
  #expect(
    commands == [
      ["browser.t3.open", window.uuidString, "window", link],
      ["browser.t3.open_web", window.uuidString, "current", link],
    ])
}

@Test @MainActor func t3SharedWindowPinConcealsTheForeignAddressInEveryMode() throws {
  let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
  defer { try? FileManager.default.removeItem(at: file) }
  let browser = try BrowserController(store: BrowserStore(file: file))
  try browser.execute(["browser.window.activate", "Docs"])
  try browser.execute(["browser.t3.open", "Docs", "tab", link])
  let pin = try #require(browser.session.windows[0].selection)
  try browser.execute(["browser.tab.pin", "Docs", "current", "window"])
  try browser.execute(["browser.workspace.create", "private"])
  try browser.execute(["browser.workspace.switch", "Docs", "private"])
  try browser.execute(["browser.tab.select", "Docs", pin.uuidString])
  for mode in ["vertical", "horizontal", "minimal", "content"] {
    try browser.execute(["browser.window.mode", "Docs", mode])
    let window = browser.session.windows[0]
    let scene = BrowserScene(
      window: window, settings: BrowserSettings(), profiles: browser.session.workspaces
    ) { _ in }
    #expect(scene.address.isEmpty)
    #expect(!scene.tabTitle(window.tabs[0]).contains("thread"))
    #expect(window.matching("environment").isEmpty)
  }
}

@Test @MainActor func t3NoticesDoNotExposeTechnicalFailures() {
  let failure = CommandError("Private server diagnostic")
  for command in BrowserCommand.allCases where command.rawValue.hasPrefix("browser.t3.") {
    let notice = BrowserScene.message(for: failure, command: command)
    #expect(!notice.contains("diagnostic"))
  }
}

@Test func t3AgentInstructionsKeepTheirSenderAndConversationRoleSeparate() {
  let message = T3Message(
    position: 1, role: "user", text: "Task", createdBy: "agent",
    senderThreadID: "agent:42")
  #expect(message.browserAuthor == .agent)
  #expect(message.role == "user")
  #expect(T3Message(position: 2, role: "user", text: "Task").browserAuthor == .unknown)
}

@Test func t3MCPInputIsNeutralUnlessASenderThreadIsKnown() {
  let input = T3Message(
    position: 1, role: "user", text: "Task", createdBy: "agent", creationSource: "mcp")
  #expect(input.browserAuthor == .mcp)
  let delegated = T3Message(
    position: 2, role: "user", text: "Task", createdBy: "agent", senderThreadID: "agent:42",
    creationSource: "mcp")
  #expect(delegated.browserAuthor == .agent)
}

@Test @MainActor func manualThreadLinksUseTheSameWebActionInBothAddressFields() {
  var session = BrowserSession()
  let id = session.newWindow()
  var calls: [[String]] = []
  let scene = BrowserScene(
    window: session.windows[0], settings: BrowserSettings(), profiles: session.workspaces
  ) { calls.append($0) }
  for input in [
    link, link + "/child", "https://app.t3.codes/threads/env/thread",
    "https://app.t3.codes/env/thread",
  ] {
    calls.removeAll()
    scene.showLocation(.new)
    scene.location?.input = input
    scene.submitLocation()
    scene.address = input
    scene.submitAddress()
    #expect(
      calls == [
        ["browser.t3.open_web", id.uuidString, "new", input],
        ["browser.t3.open_web", id.uuidString, "current", input],
      ])
  }
}

@Test @MainActor func brokenThreadInputsNeverNavigateOrLeakIntoASearch() throws {
  var session = BrowserSession()
  _ = session.newWindow()
  var calls: [[String]] = []
  let scene = BrowserScene(
    window: session.windows[0], settings: BrowserSettings(), profiles: session.workspaces
  ) { calls.append($0) }
  for input in [
    "https://app.t3.codes/threads/env/thread?prompt=run",
    "https://app.t3.codes/env/thread#fragment",
    "https://app.t3.codes/threads/env/", "https://app.t3.codes/threads/env/%XX",
    "https://app.t3.codes/env/%ZZ", "app.t3.codes/threads/bad", "broken app.t3.codes/threads/id",
    "t3-thread://v2/env/", "@t3 secret",
  ] {
    scene.showLocation(.new)
    scene.location?.input = input
    scene.submitLocation()
    scene.address = input
    scene.submitAddress()
    #expect(throws: CommandError.self) { try BrowserSettings().searchEngine.resolve(input) }
  }
  #expect(calls.isEmpty)
  let settings = "https://app.t3.codes/settings/general"
  #expect(try BrowserSettings().searchEngine.resolve(settings) == settings)
  let page = URL(string: "https://app.t3.codes/threads/env/thread?prompt=run")
  #expect(Navigation.route(page, target: .main) == .allow)
}

@Test @MainActor func aNativeOnlyLinkStillOffersTheOriginalTab() {
  let link = "t3-thread://v2/settings/general"
  var session = BrowserSession()
  let id = session.newWindow()
  var calls: [[String]] = []
  let scene = BrowserScene(
    window: session.windows[0], settings: BrowserSettings(), profiles: session.workspaces
  ) { calls.append($0) }
  scene.showLocation(.current)
  scene.location?.input = link
  scene.submitLocation()
  scene.address = link
  scene.submitAddress()
  #expect(calls == Array(repeating: ["browser.t3.open", id.uuidString, "tab", link], count: 2))
}
