import AppKit
import HyprBrowserKit
import HyprConfig
import HyprIPC
import HyprT3
import HyprWindowing

import enum HyprBrowserControl.BrowserCommand

@MainActor public enum BrowserApplication {
  public static func run() {
    do {
      let environment = try BrowserEnvironment(
        sessionID: ProcessInfo.processInfo.environment["HYPRMAC_TEST_SESSION"])
      let app = NSApplication.shared
      app.setActivationPolicy(environment.registerGlobalShortcuts ? .regular : .accessory)
      let host = BrowserHost(environment: environment)
      app.delegate = host
      withExtendedLifetime(host) { app.run() }
    } catch {
      NSLog("%@", error.localizedDescription)
      exit(1)
    }
  }
}

@MainActor final class BrowserHost: NSObject, NSApplicationDelegate, HotKeyReceiver {
  let keys = HotKeys()
  private let environment: BrowserEnvironment
  private let windows: BrowserWindows
  private lazy var tiling = WindowTiling(session: environment.session) { [weak self] tiles in
    self?.windows.applyTiles(tiles)
  }
  private var monitor: Any?
  private var settings: BrowserSettings?
  private var shortcuts: BrowserShortcuts?
  private lazy var menu = BrowserMenu { [weak self] in self?.performCommand($0) }
  private lazy var runtime: BrowserRuntime = BrowserRuntime(
    environment: environment, current: { [weak self] in self?.windows.current },
    activity: { [weak self] in self?.windows.activity ?? (0, [], []) },
    canPin: { [weak self] in self?.windows.canPin($0) ?? false },
    register: { [weak self] in try self?.keys.replace($0) },
    makeT3Client: { [environment] endpoint, profile in
      guard environment.session == nil else { throw T3Error.unavailable }
      return try T3MCPClient(endpoint: endpoint, profileID: profile) { NSWorkspace.shared.open($0) }
    },
    discoverT3: { [environment] in
      guard environment.session == nil else { return nil }
      let file = URL.homeDirectory.appending(path: ".t3/userdata/server-runtime.json")
      return await T3Desktop.discover(runtimeFile: file)
    },
    present: { [weak self] session, config, effect in
      guard let self else { return }
      if self.settings != config {
        self.shortcuts = try BrowserShortcuts(settings: config)
        self.settings = config
      }
      self.menu.update(session, config: config)
      try self.windows.present(session, settings: config, effect: effect)
    })

  init(environment: BrowserEnvironment) {
    self.environment = environment
    windows = BrowserWindows(environment: environment)
  }

  func applicationDidFinishLaunching(_ notification: Notification) {
    do {
      if environment.registerGlobalShortcuts { try keys.install() }
      windows.connections = runtime.connections
      windows.didFocus = { [weak self] id in self?.runtime.didFocus(id) }
      windows.send = { [weak self] in self?.performCommand($0, verified: $1) }
      windows.didReceive = { [weak self] event, request in
        do { try self?.runtime.receive(event, from: request) } catch { self?.report(error) }
      }
      try runtime.start(waitingForActivation: CommandLine.arguments.contains("--await-activation"))
      tiling.start()
      monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
        let code = event.keyCode
        let flags = event.modifierFlags
        let repeated = event.isARepeat
        let handled = MainActor.assumeIsolated {
          guard let self, self.windows.current != nil,
            let args = self.shortcuts?.match(code, flags: flags)
          else { return false }
          if !repeated { self.performCommand(args) }
          return true
        }
        return handled ? nil : event
      }
    } catch {
      report(error)
      if environment.registerGlobalShortcuts {
        let text = AppText(
          settings?.language ?? (try? BrowserSettings.read(environment.config))?.language)
        let alert = NSAlert()
        alert.messageText = text("HyprBrowser could not start.")
        alert.informativeText = error.localizedDescription
        alert.addButton(withTitle: text("OK"))
        alert.runModal()
      }
      NSApp.terminate(nil)
    }
  }

  func performCommand(_ args: [String]) { performCommand(args, verified: nil) }

  private func performCommand(_ args: [String], verified desktop: T3Desktop?) {
    Task.immediate {
      do {
        if let desktop {
          try runtime.execute(args, desktop: desktop)
        } else {
          try await runtime.perform(args)
        }
      } catch is SupersededDesktopRequest {
        return
      } catch {
        report(error, command: args.first.flatMap(BrowserCommand.init(rawValue:)))
      }
    }
  }

  private func report(_ error: any Error, command: BrowserCommand? = nil) {
    NSLog("%@", error.localizedDescription)
    windows.showError { BrowserScene.message(for: error, command: command, text: $0) }
  }

  func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool
  {
    guard !flag else { return true }
    if let window = runtime.session?.windows.first(where: \.isOpen) {
      performCommand(["browser.window.activate", window.id.uuidString])
    } else {
      performCommand(["browser.window.new"])
    }
    return false
  }

  func applicationWillTerminate(_ notification: Notification) {
    tiling.stop()
    if let monitor { NSEvent.removeMonitor(monitor) }
    runtime.stop()
  }

  func applicationDidBecomeActive(_ notification: Notification) { tiling.refresh() }
}
