#if DEBUG
  import AppKit
  import HyprBrowserKit
  import HyprIPC
  import Testing
  import WebKit

  @testable import HyprBrowserApp

  /// Run only through scripts/test-browser-pins.py after approval for this specific run.
  @Test(.enabled(if: ProcessInfo.processInfo.environment["HYPRBROWSER_PIN_TEST"] != nil))
  @MainActor func webKitPinNavigation() async throws {
    let env = ProcessInfo.processInfo.environment
    let directory = URL(filePath: try #require(env["HYPRBROWSER_PIN_TEST"]))
    let origin = try #require(env["PIN_ORIGIN"].flatMap(UInt16.init))
    let target = try #require(env["PIN_TARGET"].flatMap(UInt16.init))
    try #require(origin != target)
    NSApplication.shared.setActivationPolicy(.accessory)
    let panel = PinTestPanel(
      contentRect: NSRect(x: 40, y: 40, width: 360, height: 160),
      styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
    panel.isReleasedWhenClosed = false
    panel.hidesOnDeactivate = false
    panel.ignoresMouseEvents = true
    panel.orderFront(nil)
    defer { panel.close() }

    let source = "http://127.0.0.1:\(origin)"
    var completed: [String] = []
    for scenario in PinScenario.allCases {
      do {
        let destination = "http://127.0.0.1:\(target)/\(scenario.destination)"
        let store = try BrowserStore(
          file: directory.appending(path: "\(scenario.rawValue).sqlite3"))
        try await checkPin(
          scenario, source: source, destination: destination, panel: panel,
          browser: BrowserController(store: store))
        completed.append(scenario.rawValue)
      } catch {
        Issue.record(error, "WebKit pin case \(scenario.rawValue)")
      }
    }
    try completed.joined(separator: "\n").write(
      to: directory.appending(path: "finished"), atomically: true, encoding: .utf8)
  }

  @MainActor private func checkPin(
    _ scenario: PinScenario, source: String, destination: String, panel: PinTestPanel,
    browser: BrowserController
  ) async throws {
    let start = source + "/" + scenario.rawValue
    var window: BrowserWindow { browser.session.windows[0] }
    try browser.execute(["browser.window.activate", "Docs"])
    try browser.execute(["browser.workspace.create", "Arbeit"])
    try browser.execute(["browser.workspace.create", "Privat"])
    try browser.execute(["browser.workspace.switch", "Docs", "Arbeit"])
    let work = window.workspace
    try browser.execute(["browser.tab.open", "Docs", start])
    let pin = try #require(window.selection)
    try browser.execute(["browser.tab.pin", "Docs", "current", "window"])
    try browser.execute(["browser.workspace.switch", "Docs", "Privat"])
    let personal = window.workspace
    try browser.execute(["browser.tab.select", "Docs", pin.uuidString])
    try #require(window.workspace == personal && window.selection == pin)
    try #require(window.selectedTab?.pin?.workspace == work && personal != work)

    let environment = try BrowserEnvironment(sessionID: UUID().uuidString)
    let pages = PagePool(
      makeStore: environment.storage,
      makePage: { request, storage in
        WebKitPage(
          request: request, storage: storage, environment: environment,
          currentPin: { request.pin(in: browser.session) }
        ) { page, event in
          do { try browser.receive(event, from: page.request) } catch { Issue.record(error) }
        }
      })
    let page = try #require(pages.page(for: window))
    try #require(page.request.workspace == work)
    panel.contentView = page.view
    defer {
      page.view.stopLoading()
      panel.contentView = nil
    }
    try await waitFor("fixture to load") {
      !page.view.isLoading && page.view.title == (scenario.input == nil ? "attempted" : "ready")
    }
    if let input = scenario.input {
      try panel.sendInput(to: page.view, input: input)
      try await waitFor("DOM evidence: \(scenario.evidence)") {
        page.view.title == scenario.evidence || page.view.title == "unconfirmed"
      }
      try #require(page.view.title == scenario.evidence, "No trusted DOM gesture")
    }
    print("WebKit \(scenario.rawValue): \(scenario.evidence)")

    if let anchor = scenario.anchor {
      let section = start + anchor
      try await waitFor("first fragment") { window.selectedTab?.address == section }
      try panel.sendInput(to: page.view, input: .primary)
      try await waitFor("repeat fragment") { page.view.title == "trusted-repeat" }
      try await waitFor("repeat title") { window.selectedTab?.title == "trusted-repeat" }
      try #require(page.load.canPin(section, displayed: page.view.url))
      try #require(window.workspace == personal && window.selection == pin)
      try #require(!page.showPinNotice && page.failure == nil)
      try await checkSPAUpdate(scenario, page: page, source: source, browser: browser)
      return
    }

    if scenario.opensTab {
      try await waitFor("normal tab in Arbeit") { window.selection != pin }
      try #require(window.workspace == work)
      try #require(window.tabIDs.count == 2)
      try #require(window.tabs.map(\.address) == [start, destination])
      try #require(window.tabs.first?.id == pin && window.tabs.first?.pin?.workspace == work)
      try #require(window.selectedTab?.pin == nil)
      try #require(window.selectedTab?.address == destination)
      let tab = try #require(pages.page(for: window))
      panel.contentView = tab.view
      defer { tab.view.stopLoading() }
      try await waitFor("external GET in Arbeit") {
        !tab.view.isLoading && window.selectedTab?.title == "destination"
      }
      try #require(tab.view.url?.absoluteString == destination)
      try #require(tab.load.canPin(destination, displayed: tab.view.url))
      return
    }

    if scenario.redirects {
      try await waitFor("redirect decision") {
        (page.showPinNotice && !page.view.isLoading) || window.selection != pin
      }
      #expect(page.showPinNotice, "\(scenario.rawValue)")
    }
    // Include late callbacks and popups suppressed before the delegate is called.
    try await Task.sleep(for: .milliseconds(750))
    try #require(window.workspace == personal && window.selection == pin, "\(scenario.rawValue)")
    #expect(window.tabIDs == [pin], "\(scenario.rawValue)")
    #expect(window.selectedTab?.address == start, "\(scenario.rawValue)")
    #expect(page.failure == nil, "\(scenario.rawValue)")
    #expect(!page.view.isLoading, "\(scenario.rawValue)")
    let location = try await page.view.evaluateJavaScript("location.href") as? String
    #expect(location == start, "\(scenario.rawValue)")
    guard scenario.redirects else { return }
    if scenario == .post {
      try browser.execute(["browser.tab.unpin", "Docs", "current"])
      #expect(window.workspace == personal && window.tabs.isEmpty)
      try browser.execute(["browser.workspace.switch", "Docs", "Arbeit"])
      try #require(window.selection == pin && window.selectedTab?.pin == nil)
      #expect(pages.page(for: window) === page)
    }
    try await checkSPAUpdate(scenario, page: page, source: source, browser: browser)
  }

  @MainActor private func checkSPAUpdate(
    _ scenario: PinScenario, page: WebKitPage, source: String, browser: BrowserController
  ) async throws {
    _ = try await page.view.evaluateJavaScript(
      "history.pushState({}, '', '/spa'); document.title = 'updated'; void 0")
    try await waitFor("SPA update after \(scenario.rawValue)") {
      let tab = browser.session.windows[0].selectedTab
      return tab?.address == source + "/spa" && tab?.title == "updated"
    }
  }

  @MainActor private func waitFor(_ description: String, until ready: () -> Bool) async throws {
    let deadline = ContinuousClock.now + .seconds(5)
    while !ready() {
      guard ContinuousClock.now < deadline else { throw CommandError("Timed out: \(description)") }
      try await Task.sleep(for: .milliseconds(25))
    }
  }
#endif
