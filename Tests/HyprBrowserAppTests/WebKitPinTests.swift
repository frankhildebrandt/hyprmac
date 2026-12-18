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
    let panel = NSPanel(
      contentRect: NSRect(x: 40, y: 40, width: 360, height: 160),
      styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
    panel.isReleasedWhenClosed = false
    panel.hidesOnDeactivate = false
    panel.ignoresMouseEvents = true
    panel.orderFront(nil)
    defer { panel.close() }

    for scenario in ["link", "redirect", "post", "automatic", "popup"] {
      do {
        let source = "http://127.0.0.1:\(origin)"
        let destination = "http://127.0.0.1:\(target)/\(scenario)"
        let store = try BrowserStore(file: directory.appending(path: "\(scenario).sqlite3"))
        try await checkPin(
          scenario, source: source, destination: destination, panel: panel,
          browser: BrowserController(store: store))
      } catch {
        Issue.record(error, "WebKit pin case \(scenario)")
      }
    }
    try Data().write(to: directory.appending(path: "finished"))
  }

  @MainActor private func checkPin(
    _ scenario: String, source: String, destination: String, panel: NSPanel,
    browser: BrowserController
  ) async throws {
    let start = source + "/" + scenario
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
    let automatic = scenario == "automatic" || scenario == "popup"
    try await waitFor("fixture to load") {
      !page.view.isLoading && page.view.title == (automatic ? "attempted" : "ready")
    }
    if !automatic {
      try click(page.view)
      try await waitFor("trusted click and navigation decision") {
        page.showPinNotice || window.selection != pin || page.view.title == "untrusted"
      }
      try #require(page.view.title != "untrusted", "WebKit rejected the local click")
    }

    if scenario == "link" {
      try #require(window.workspace == work)
      #expect(window.tabIDs.count == 2)
      #expect(window.tabs.map(\.address) == [start, destination])
      #expect(window.tabs.first?.id == pin && window.tabs.first?.pin?.workspace == work)
      #expect(window.selectedTab?.pin == nil)
      try #require(window.selectedTab?.address == destination)
      let tab = try #require(pages.page(for: window))
      panel.contentView = tab.view
      defer { tab.view.stopLoading() }
      try await waitFor("external GET in Arbeit") { window.selectedTab?.title == "destination" }
      return
    }

    if !automatic {
      try await waitFor("redirect cancellation") { !page.view.isLoading }
      #expect(page.showPinNotice, "\(scenario)")
    }
    // Include late callbacks and popups suppressed before the delegate is called.
    try await Task.sleep(for: .milliseconds(750))
    try #require(window.workspace == personal && window.selection == pin, "\(scenario)")
    #expect(window.tabIDs == [pin], "\(scenario)")
    #expect(window.selectedTab?.address == start, "\(scenario)")
    #expect(page.failure == nil, "\(scenario)")
    #expect(!page.view.isLoading, "\(scenario)")
    let location = try await page.view.evaluateJavaScript("location.href") as? String
    #expect(location == start, "\(scenario)")
    guard !automatic else { return }
    if scenario == "post" {
      try browser.execute(["browser.tab.unpin", "Docs", "current"])
      #expect(window.workspace == personal && window.tabs.isEmpty)
      try browser.execute(["browser.workspace.switch", "Docs", "Arbeit"])
      try #require(window.selection == pin && window.selectedTab?.pin == nil)
      #expect(pages.page(for: window) === page)
    }
    _ = try await page.view.evaluateJavaScript(
      "history.pushState({}, '', '/spa'); document.title = 'updated'; void 0")
    try await waitFor("SPA update after \(scenario)") {
      window.selectedTab?.address == source + "/spa" && window.selectedTab?.title == "updated"
    }
  }

  /// Send only to this web view's hit target. Never post events to the system or app queue.
  @MainActor private func click(_ view: WKWebView) throws {
    let panel = try #require(view.window)
    let center = NSPoint(x: view.bounds.midX, y: view.bounds.midY)
    let target = try #require(view.hitTest(center))
    try #require(target === view || target.isDescendant(of: view))
    let location = view.convert(center, to: nil)
    for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
      let event = try #require(
        NSEvent.mouseEvent(
          with: type, location: location, modifierFlags: [],
          timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: panel.windowNumber,
          context: nil, eventNumber: 1, clickCount: 1, pressure: type == .leftMouseDown ? 1 : 0))
      if type == .leftMouseDown {
        target.mouseDown(with: event)
      } else {
        target.mouseUp(with: event)
      }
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
