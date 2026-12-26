import AppKit
import HyprConfig
import HyprDictation
import HyprIPC
import SwiftUI

@MainActor public enum VoiceApplication {
  public static func run() {
    let app = NSApplication.shared
    app.setActivationPolicy(.accessory)
    app.mainMenu = .editing()
    let host = VoiceHost()
    app.delegate = host
    withExtendedLifetime(host) { app.run() }
  }
}

@MainActor final class VoiceHost: NSObject, NSApplicationDelegate, HotKeyReceiver {
  let keys = HotKeys()
  let runtime = VoiceRuntime()
  let setup = VoiceSetup()
  var monitor: OptionMonitor?
  var connecting: Task<Void, Never>?
  var linkedKeys: [Bool]?
  var translating: Task<Void, Never>?
  let activation = ActivationListener()
  var awake = true
  var firstLaunch = true
  var hold = HoldKey()
  var deferredReload = false
  private let watch = ConfigWatch()
  private var dictionaryWatch: ConfigWatch?
  private var contextWatch: ConfigWatch?
  private var server: LocalServer?
  private var preferences: NSWindow?
  private var panel: DictationPanel?
  private lazy var menu = VoiceMenu { [weak self] in self?.perform($0) }

  func applicationDidFinishLaunching(_ notification: Notification) {
    do {
      server = try runtime.listen(session: nil)
      runtime.diagnostics = VoiceDiagnostics(directory: Endpoint.voice.directory(session: nil))
      runtime.playback.dampen = OutputDamping.begin
      runtime.playback.output = SystemOutput.current
      runtime.playback.transport = .system
      runtime.hasProposal = { [weak self] in self?.setup.proposal != nil }
      runtime.rewriter = { [weak self] mode, profile in self?.setup.rewriter(mode, profile) }
      runtime.application = { [weak self] command in try self?.handle(command) }
      runtime.propose = { [weak self] args in
        try self?.setup.offer(args)
        self?.showPreferences()
      }
      runtime.changed = { [weak self] in self?.present() }
      setup.accessChanged = { [weak self] in self?.updateMonitor() }
      setup.settingsChanged = { [weak self] settings in
        self?.runtime.settings = settings
        self?.prepareTranslations(settings)
        self?.present()
      }
      prepareActivation()
      setup.reload = { [weak self] in self?.refresh() }
      try keys.install { [weak self] args in self?.binding(args, pressed: false) }
      try watch.start(setup.config) { [weak self] in self?.refresh() }
      dictionaryWatch = try setup.watchDictionary()
      contextWatch = try setup.watchContexts()
      refresh()
      let workspace = NSWorkspace.shared.notificationCenter
      for signal in [
        NSWorkspace.willSleepNotification, NSWorkspace.screensDidSleepNotification,
        NSWorkspace.sessionDidResignActiveNotification,
      ] {
        workspace.addObserver(self, selector: #selector(suspend), name: signal, object: nil)
      }
      for signal in [
        NSWorkspace.didWakeNotification, NSWorkspace.screensDidWakeNotification,
        NSWorkspace.sessionDidBecomeActiveNotification,
      ] {
        workspace.addObserver(self, selector: #selector(resume), name: signal, object: nil)
      }
      workspace.addObserver(
        self, selector: #selector(started(_:)), name: NSWorkspace.didLaunchApplicationNotification,
        object: nil)
      if connecting == nil { finishSetup() }
    } catch {
      NSLog(
        "HyprVoice could not initialize its local controls: %@", error.localizedDescription)
      NSApp.terminate(nil)
    }
  }

  func applicationDidBecomeActive(_ notification: Notification) {
    // A global event monitor does not receive releases delivered to our own windows.
    if monitor != nil || runtime.link != nil {
      monitor?.reset()
      try? runtime.hold(.cancel)
    }
    setup.refresh()
    if !setup.hasAccess && connecting == nil { updateMonitor() }
  }

  func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool
  {
    if runtime.state.dictation.phase == .idle { showPreferences() }
    return false
  }

  func applicationWillTerminate(_ notification: Notification) {
    NSWorkspace.shared.notificationCenter.removeObserver(self)
    runtime.changed = {}
    activation.update(nil)
    connecting?.cancel()
    setup.cancelDownload()
    runtime.link?.ended = {}
    runtime.link?.close()
    runtime.clear()
    runtime.diagnostics?.flush()
    watch.stop()
    dictionaryWatch?.stop()
    contextWatch?.stop()
    monitor?.stop()
    server?.stop()
  }

  @objc private func suspend() {
    if runtime.state.visible || runtime.opening != nil {
      runtime.state.confirmation = nil
      perform(.cancel)
    }
    hold = HoldKey()
    monitor?.reset()
    awake = false
    present()
  }

  @objc private func resume() {
    awake = true
    present()
  }

  func finishSetup() {
    guard firstLaunch else { return }
    firstLaunch = false
    if let page = setup.faultyPage { setup.page = page }
    if !setup.configured || setup.faultyPage != nil || !setup.hasAccess || !setup.microphone {
      showPreferences()
    }
  }

  private func handle(_ action: VoiceCommand) throws {
    switch action {
    case .chatgpt, .dictionary:
      setup.page = action == .dictionary ? .dictionary : .chatgpt
      showPreferences()
    case .settings:
      switch runtime.state.failure {
      case .missingModel, .speechUnavailable: setup.page = .models
      case .key, .microphone, .accessibility: setup.page = .general
      default: break
      }
      runtime.state.failure = nil
      showPreferences()
    case .reload: try reload()
    case .quit: DispatchQueue.main.async { NSApp.terminate(nil) }
    default: break
    }
  }

  private func showPreferences() {
    setup.refresh()
    if preferences == nil {
      let controller = NSHostingController(rootView: VoicePreferences(setup))
      controller.sizingOptions = [.preferredContentSize]
      let window = NSWindow(contentViewController: controller)
      window.styleMask = [.titled, .closable]
      window.isReleasedWhenClosed = false
      window.center()
      preferences = window
    }
    preferences?.title = "HyprVoice"
    NSApp.activate()
    preferences?.makeKeyAndOrderFront(nil)
  }

  func present() {
    if deferredReload, runtime.state.dictation.phase == .idle {
      deferredReload = false
      refresh()
      return
    }
    updateActivation()
    menu.update(runtime.state, setup: setup)
    if panel == nil, runtime.state.visible { panel = DictationPanel() }
    panel?.show(runtime.state, text: setup.text) { [weak self] in self?.perform($0) }
  }
}
