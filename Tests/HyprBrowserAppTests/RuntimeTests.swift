import Foundation
import HyprBrowserApp
import HyprBrowserKit
import HyprIPC
import Testing

@Test @MainActor func theBrowserSocketRunsStandaloneAndPresentsOnlyCommittedChanges() async throws {
  let session = UUID()
  let environment = try BrowserEnvironment(sessionID: session.uuidString)
  defer { try? FileManager.default.removeItem(at: environment.root) }
  var effects: [BrowserEffect] = []
  let runtime = BrowserRuntime(environment: environment) { state, _, effect in
    let stored = try BrowserStore(file: environment.database)
    #expect(stored.session == state)
    effects.append(effect)
  }
  try runtime.start(waitingForActivation: true)
  defer { runtime.stop() }
  let request =
    #"{"jsonrpc":"2.0","id":9,"method":"browser.window.activate","params":{"window":"Docs"}}"#
  let reply = try await Task.detached {
    try Endpoint.browser.call(request, session: session)
  }.value
  let id = try #require(runtime.session?.windows.first?.id)
  #expect(reply.contains(id.uuidString))
  #expect(effects == [.none, .focus(id)])
  let status = try runtime.execute(["browser.status"])
  #expect((status["windows"] as? [Message])?.count == 1)
  #expect(effects.count == 2)
}

@Test @MainActor func runtimeReloadReportsErrorsAndKeepsTheLastValidConfiguration() throws {
  let env = try BrowserEnvironment(sessionID: UUID().uuidString)
  defer { try? FileManager.default.removeItem(at: env.root) }
  var modes: [BrowserMode] = []
  let runtime = BrowserRuntime(environment: env) { _, config, _ in modes.append(config.mode) }
  try runtime.start(waitingForActivation: false)
  defer { runtime.stop() }
  try "option('mode','minimal')".write(to: env.config, atomically: true, encoding: .utf8)
  try runtime.execute(["browser.config.reload"])
  try "option('mode','invalid')".write(to: env.config, atomically: true, encoding: .utf8)
  #expect(throws: CommandError.self) { try runtime.execute(["browser.config.reload"]) }
  let status = try runtime.execute(["browser.status"])
  #expect((status["configError"] as? String)?.contains("mode") == true)
  #expect(modes == [.vertical, .minimal])
}

@Test @MainActor func anInvalidStartupFileCanBeFixedThroughTheRunningBrowser() throws {
  let env = try BrowserEnvironment(sessionID: UUID().uuidString)
  try FileManager.default.createDirectory(
    at: env.root, withIntermediateDirectories: false,
    attributes: [.posixPermissions: 0o700])
  defer { try? FileManager.default.removeItem(at: env.root) }
  try "unknown()".write(to: env.config, atomically: true, encoding: .utf8)
  let runtime = BrowserRuntime(environment: env) { _, _, _ in }
  try runtime.start(waitingForActivation: false)
  defer { runtime.stop() }
  let broken = try runtime.execute(["browser.status"])
  #expect(broken["configError"] != nil)
  #expect(runtime.session?.windows.count == 1)
  try "workspace('Docs')".write(to: env.config, atomically: true, encoding: .utf8)
  try runtime.execute(["browser.config.reload"])
  #expect(try runtime.execute(["browser.status"])["configError"] == nil)
  #expect(runtime.session?.workspaces.last?.name == "Docs")
}

@Test @MainActor
func runtimeRoutesCurrentToTheFocusedIDAndSuppressesRealGlobalRegistrationsInTests() throws {
  let env = try BrowserEnvironment(sessionID: UUID().uuidString)
  defer { try? FileManager.default.removeItem(at: env.root) }
  var current: UUID?
  var registered = false
  let runtime = BrowserRuntime(
    environment: env, current: { current },
    register: { _ in
      registered = true
    }, present: { _, _, _ in })
  try runtime.start(waitingForActivation: false)
  defer { runtime.stop() }
  try runtime.execute(["browser.window.activate", "Docs"])
  current = runtime.session?.windows.last?.id
  try runtime.execute(["browser.tab.open", "current", "http://127.0.0.1"])
  #expect(runtime.session?.windows.first?.tabs.count == 0)
  #expect(runtime.session?.windows.last?.tabs.count == 1)
  try "bind({global='alt+j'}, 'browser.status')".write(
    to: env.config, atomically: true, encoding: .utf8)
  try runtime.execute(["browser.config.reload"])
  #expect(registered == false)
}

@Test @MainActor func engineEventsAreSavedBeforeTheSurfaceReceivesAnUpdatedTitle() throws {
  let env = try BrowserEnvironment(sessionID: UUID().uuidString)
  defer { try? FileManager.default.removeItem(at: env.root) }
  var lastTitle: String?
  let runtime = BrowserRuntime(environment: env) { session, _, _ in
    lastTitle = session.windows.first?.tabs.first?.title
  }
  try runtime.start(waitingForActivation: true)
  defer { runtime.stop() }
  try runtime.execute(["browser.window.activate", "Docs"])
  try runtime.execute(["browser.tab.open", "Docs", "http://127.0.0.1"])
  let state = try #require(runtime.session?.windows.first)
  let pool = PagePool(makeStore: { $0 }, makePage: { request, _ in request })
  let request = try #require(pool.page(for: state))
  try runtime.receive(.changed(address: "http://127.0.0.1/docs", title: "Docs"), from: request)
  #expect(lastTitle == "Docs")
  let stored = try BrowserStore(file: env.database)
  #expect(stored.session.windows.first?.tabs.first?.title == lastTitle)
}

@Test @MainActor func statusSeparatesVisibleWindowsAndLivePagesFromSavedTabCounts() throws {
  let env = try BrowserEnvironment(sessionID: UUID().uuidString)
  defer { try? FileManager.default.removeItem(at: env.root) }
  var visible: [UUID] = []
  let runtime = BrowserRuntime(
    environment: env, activity: { (2, visible, Array(visible.prefix(1))) },
    present: { session, _, _ in
      visible = session.windows.filter(\.isOpen).map(\.id)
    })
  try runtime.start(waitingForActivation: false)
  defer { runtime.stop() }
  try runtime.execute(["browser.window.activate", "Docs"])
  let status = try runtime.execute(["browser.status"])
  #expect(status["loadedPages"] as? Int == 2)
  #expect(status["visible"] as? [String] == visible.map(\.uuidString))
  #expect(status["tiled"] as? [String] == [visible[0].uuidString])
  #expect(status["configError"] == nil)
}

@Test @MainActor func stoppingTheBrowserDoesNotRecreateARemovedSessionDirectory() async throws {
  let env = try BrowserEnvironment(sessionID: UUID().uuidString)
  defer { try? FileManager.default.removeItem(at: env.root) }
  let runtime = BrowserRuntime(environment: env) { _, _, _ in }
  try runtime.start(waitingForActivation: false)
  try "workspace('Docs')".write(to: env.config, atomically: true, encoding: .utf8)
  try await Task.sleep(for: .milliseconds(50))
  runtime.stop()
  try FileManager.default.removeItem(at: env.root)
  try await Task.sleep(for: .milliseconds(350))
  #expect(!FileManager.default.fileExists(atPath: env.root.path))
  #expect(runtime.session == nil)
}

@Test @MainActor func theRestartedBrowserReportsAndWakesAPinInItsOriginalStore() throws {
  let env = try BrowserEnvironment(sessionID: UUID().uuidString)
  defer { try? FileManager.default.removeItem(at: env.root) }
  let initial = BrowserRuntime(environment: env) { _, _, _ in }
  try initial.start(waitingForActivation: true)
  try initial.execute(["browser.window.activate", "Docs"])
  try initial.execute(["browser.tab.open", "Docs", "http://127.0.0.1/start"])
  let state = try #require(initial.session?.windows.first)
  let pin = try #require(state.selection)
  try initial.execute(["browser.tab.pin", "Docs", "current", "window"])
  try initial.execute(["browser.navigate", "Docs", "http://127.0.0.1/docs"])
  try initial.execute(["browser.workspace.create", "private"])
  try initial.execute(["browser.workspace.switch", "Docs", "private"])
  try initial.execute(["browser.tab.select", "Docs", pin.uuidString])
  try initial.execute(["browser.tab.close", "Docs", "current"])
  initial.stop()

  let pages = PagePool(makeStore: { $0 }, makePage: { request, store in (request, store) })
  let runtime = BrowserRuntime(environment: env) { session, _, _ in
    pages.discardClosed(in: session)
    _ = try pages.page(for: session.window(state.id))
  }
  try runtime.start(waitingForActivation: false)
  defer { runtime.stop() }
  let list = try runtime.execute(["browser.tab.list", "Docs", "0"])
  let rows = try #require(list["tabs"] as? [Message])
  let metadata = try #require(rows.first?["pin"] as? Message)
  #expect(metadata["unloaded"] as? Bool == true)
  #expect(pages.count == 0)
  try runtime.execute(["browser.tab.select", "Docs", pin.uuidString])
  let current = try #require(try runtime.session?.window(state.id))
  let (page, store) = try #require(pages.page(for: current))
  #expect(store == state.workspace)
  #expect(store != current.workspace)
  #expect(page.address == "http://127.0.0.1/start")
  #expect(try BrowserStore(file: env.database).session.window(state.id).selection == pin)
}

@Test @MainActor func theBrowserAcceptsLanguageOverrides() throws {
  let env = try BrowserEnvironment(sessionID: UUID().uuidString)
  defer { try? FileManager.default.removeItem(at: env.root) }
  var languages: [String?] = []
  let runtime = BrowserRuntime(environment: env) { _, config, _ in
    languages.append(config.language?.rawValue)
  }
  try runtime.start(waitingForActivation: true)
  defer { runtime.stop() }
  func reload(_ source: String) throws {
    try source.write(to: env.config, atomically: true, encoding: .utf8)
    try runtime.execute(["browser.config.reload"])
  }
  try reload("option('language','it')")
  #expect(throws: CommandError.self) { try reload("option('language','en-US')") }
  #expect(languages == [nil, "it"])
  try reload("")
  #expect(languages == [nil, "it", nil])
}
