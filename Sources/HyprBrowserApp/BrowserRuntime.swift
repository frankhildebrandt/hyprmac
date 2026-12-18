import Foundation
import HyprBrowserControl
import HyprBrowserKit
import HyprConfig
import HyprIPC

@MainActor package final class BrowserRuntime {
  package typealias Activity = (loadedPages: Int, visible: [UUID], tiled: [UUID])
  private let environment: BrowserEnvironment
  private let activity: () -> Activity
  private let current: () -> UUID?
  private let canPin: (BrowserTab) -> Bool
  private let register: ([String: [String]]) throws -> Void
  private let present: (BrowserSession, BrowserSettings, BrowserEffect) throws -> Void
  private let watcher = ConfigWatch()
  private var configError: String?
  private var server: LocalServer?
  private var controller: BrowserController?
  package var session: BrowserSession? { controller?.session }

  package init(
    environment: BrowserEnvironment, current: @escaping () -> UUID? = { nil },
    activity: @escaping () -> Activity = { (0, [], []) },
    canPin: @escaping (BrowserTab) -> Bool = { _ in true },
    register: @escaping ([String: [String]]) throws -> Void = { _ in },
    present: @escaping (BrowserSession, BrowserSettings, BrowserEffect) throws -> Void
  ) {
    self.environment = environment
    self.present = present
    self.current = current
    self.canPin = canPin
    self.activity = activity
    self.register = environment.registerGlobalShortcuts ? register : { _ in }
  }

  package func start(waitingForActivation: Bool) throws {
    server = try LocalServer(directory: environment.root) { [weak self] line in
      DispatchQueue.main.sync {
        BrowserCommand.reply(line) { args in
          guard let self else { throw CommandError("Browser is stopping") }
          return try self.execute(args)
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

  @discardableResult
  package func execute(_ args: [String]) throws -> Message {
    guard let controller else { throw CommandError("Browser is not ready") }
    let previous = controller.session
    let result = try controller.execute(args, current: current())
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
      try present(controller.session, controller.settings, .none)
    }
  }

  package func stop() {
    watcher.stop()
    server?.stop()
    server = nil
    controller = nil
  }
}
