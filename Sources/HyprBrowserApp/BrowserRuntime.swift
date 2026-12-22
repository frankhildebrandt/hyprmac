import Foundation
import HyprBrowserControl
import HyprBrowserKit
import HyprConfig
import HyprIPC
import HyprT3

@MainActor package final class BrowserRuntime {
  package typealias Activity = (loadedPages: Int, visible: [UUID], tiled: [UUID])
  package typealias MakeT3Client = @MainActor (URL, UUID) throws -> any T3Client
  let connections: T3Connections
  private let makeT3Client: MakeT3Client
  private let environment: BrowserEnvironment
  private let activity: () -> Activity
  let current: () -> UUID?
  private let canPin: (BrowserTab) -> Bool
  private let register: ([String: [String]]) throws -> Void
  private let present: (BrowserSession, BrowserSettings, BrowserEffect) throws -> Void
  private let watcher = ConfigWatch()
  private var recentWindows: [UUID] = []
  private var configError: String?
  private var server: LocalServer?
  private(set) var controller: BrowserController?
  package var session: BrowserSession? { controller?.session }

  package init(
    environment: BrowserEnvironment, current: @escaping () -> UUID? = { nil },
    activity: @escaping () -> Activity = { (0, [], []) },
    canPin: @escaping (BrowserTab) -> Bool = { _ in true },
    register: @escaping ([String: [String]]) throws -> Void = { _ in },
    makeT3Client: MakeT3Client? = nil,
    discoverT3: @escaping DiscoverT3 = { nil },
    present: @escaping (BrowserSession, BrowserSettings, BrowserEffect) throws -> Void
  ) {
    self.environment = environment
    connections = T3Connections(discover: discoverT3)
    self.makeT3Client = makeT3Client ?? { _, _ in throw T3Error.unavailable }
    self.present = present
    self.current = current
    self.canPin = canPin
    self.activity = activity
    self.register = environment.registerGlobalShortcuts ? register : { _ in }
  }

  package func start(waitingForActivation: Bool) throws {
    server = try LocalServer(directory: environment.root) {
      [weak self, discoverT3 = connections.discover] line in
      BrowserCommand.reply(line) { args in
        let discover = Self.needsDesktop(args)
        let request = try discover ? DispatchQueue.main.sync { try self?.begin(args) } : nil
        let desktop = discover ? Self.waitForDesktop(discoverT3) : nil
        return try DispatchQueue.main.sync {
          guard let self else { throw CommandError("Browser is stopping") }
          return try self.complete(args, request: request, desktop: desktop)
        }
      }
    }
    let browser = try BrowserController(
      store: BrowserStore(file: environment.database), canPin: canPin)
    var settings = BrowserSettings()
    do {
      let candidate = try BrowserSettings.read(environment.config)
      try register(candidate.globalBindings)
      settings = candidate
    } catch { configError = error.localizedDescription }
    try browser.start(settings: settings, waitingForActivation: waitingForActivation)
    controller = browser
    try watcher.start(environment.config) { [weak self] in
      _ = try? self?.execute(["browser.config.reload"])
    }
    try present(browser.session, browser.settings, .none)
  }

  /// External links can arrive after HyprBrowser has lost the key window to another app.
  package func didFocus(_ id: UUID) {
    recentWindows.removeAll { $0 == id }
    recentWindows.append(id)
  }

  @discardableResult
  package func execute(_ args: [String], desktop: T3Desktop? = nil) throws -> Message {
    guard let controller else { throw CommandError("Browser is not ready") }
    if let update = try UpdateCommand(args, domain: "browser") {
      return try AppUpdates.shared.perform(update)
    }
    let previous = controller.session
    defer {
      connections.pendingNavigation = connections.pendingNavigation.filter {
        $0.value.matches(controller.session)
      }
    }
    let active = current()
    let destination =
      args.first == BrowserCommand.openLink.rawValue ? active ?? recentWindows.last : active
    let result = try controller.execute(args, current: destination, desktop: desktop) {
      profile, key in
      guard let desktop, let connection = connections.profiles[profile],
        connection.matches(desktop), connection.capabilities != nil
      else {
        return nil
      }
      return connection.search.items.first { $0.id == key }?.thread
    }
    if case .t3(let id, let command) = result.effect {
      return try connections.execute(
        command, args, window: controller.session.window(id), desktop: desktop, make: makeT3Client
      ) { target, endpoint in
        let result = try controller.openThread(
          target, in: id, dedicated: args[2] == "window", endpoint: endpoint)
        try present(controller.session, controller.settings, result.effect)
        return result.message
      }
    }
    switch result.effect {
    case .location(let id, _), .native(let id, .address), .navigate(let id, _):
      connections.pendingNavigation[id] = nil
    default: break
    }
    if result.effect == .reloadConfig {
      do {
        try controller.reload(from: environment.config, register: register)
        configError = nil
      } catch {
        configError = error.localizedDescription
        throw error
      }
    }
    if previous != controller.session || result.effect != .none {
      if !recentWindows.isEmpty {
        let open = Set(controller.session.windows.lazy.filter(\.isOpen).map(\.id))
        recentWindows.removeAll { !open.contains($0) }
      }
      connections.reconcile(controller.session)
      try present(controller.session, controller.settings, result.effect)
    }
    var message = result.message
    if args.first == "browser.status" {
      let state = activity()
      message["loadedPages"] = state.loadedPages
      message["visible"] = state.visible.map(\.uuidString)
      message["tiled"] = state.tiled.map(\.uuidString)
      message["configError"] = configError
    }
    return message
  }

  package func receive(_ event: PageEvent, from request: PageRequest) throws {
    guard let controller else { return }
    let previous = controller.session
    try controller.receive(event, from: request)
    if previous != controller.session {
      connections.pendingNavigation = connections.pendingNavigation.filter {
        $0.value.matches(controller.session)
      }
      try present(controller.session, controller.settings, .none)
    }
  }

  package func stop() {
    connections.pendingNavigation.removeAll()
    connections.stop()
    watcher.stop()
    server?.stop()
    server = nil
    controller = nil
  }
}
