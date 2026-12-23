import AppKit
import HyprAvatarControl
import HyprConfig
import HyprIPC
import HyprWindowing

@MainActor public enum AvatarApplication {
  public static func run() {
    do {
      let environment = try AvatarEnvironment(
        sessionID: ProcessInfo.processInfo.environment["HYPRMAC_TEST_SESSION"])
      guard let resources = Bundle.main.resourceURL else {
        throw CommandError("Missing stage files")
      }
      let app = NSApplication.shared
      app.setActivationPolicy(environment.registerGlobalShortcuts ? .regular : .accessory)
      let host = AvatarHost(environment: environment, files: resources.appending(path: "Stage"))
      app.delegate = host
      withExtendedLifetime(host) { app.run() }
    } catch {
      NSLog("%@", error.localizedDescription)
      exit(1)
    }
  }
}

@MainActor final class AvatarHost: NSObject, NSApplicationDelegate, HotKeyReceiver {
  let keys = HotKeys()
  private let environment: AvatarEnvironment
  private let window: AvatarWindow
  private let studio: FilmStudio
  private var monitor: Any?
  private var shown: AvatarSettings?
  private var knowsKeychain = false
  private var listed: [AddonManifest]?
  private var focused: FocusedKeys?
  private let loudspeaker = Loudspeaker()
  private lazy var menu = AvatarMenu { [weak self] in self?.runtime.run($0) }
  private lazy var microphone = Microphone(
    heard: { [weak self] in self?.window.stage.hear($0) },
    failed: { [weak self] in self?.report($0) })
  private lazy var tiling = WindowTiling(session: environment.session) { [weak self] in
    self?.window.applyTiles($0)
  }
  private lazy var runtime = AvatarRuntime(
    environment: environment, voice: VoiceDesk(send: Connection.send, listen: WordListener.hear),
    play: { [weak self] in self?.loudspeaker.play($0) },
    register: { [weak self] in try self?.keys.replace($0) },
    present: { [weak self] in self?.present($0) }, perform: { [weak self] in self?.perform($0) },
    activity: { [weak self] in self?.window.activity ?? [:] },
    confirm: { [weak self] in self?.ask(about: $0, answer: $1) },
    picture: { [weak self] in
      guard let self else { throw CommandError("HyprAvatar is stopping") }
      return try await self.window.stage.picture()
    }, shoot: studio.make)

  init(environment: AvatarEnvironment, files: URL) {
    self.environment = environment
    studio = FilmStudio(files: files, addons: environment.addons, pictures: environment.root)
    window = AvatarWindow(
      files: files, addons: environment.addons, pictures: environment.root,
      remembersFrame: environment.session == nil)
  }

  func applicationDidFinishLaunching(_ notification: Notification) {
    do {
      if environment.registerGlobalShortcuts { try keys.install() }
      try runtime.start()
    } catch {
      NSLog("%@", error.localizedDescription)
      return NSApp.terminate(nil)
    }
    window.stage.measured = { [weak self] in self?.runtime.measured($0, $1) }
    window.show()
    tiling.start()
    unlockVoice()
    monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
      let (code, flags, repeated) = (event.keyCode, event.modifierFlags, event.isARepeat)
      let handled = MainActor.assumeIsolated {
        self?.press(code, flags: flags, repeated: repeated) ?? false
      }
      return handled ? nil : event
    }
  }

  /// Test sessions have no key and stay silent. With a key in the configuration macOS has nothing to
  /// ask, until a reload finds it gone.
  private func unlockVoice() {
    guard environment.session == nil, runtime.settings.voiceKey == nil, !knowsKeychain else {
      return
    }
    knowsKeychain = true
    DispatchQueue.global(qos: .userInitiated).async { [weak self] in
      let key = VoiceKeychain.load()
      DispatchQueue.main.async { self?.runtime.useVoiceKey(key) }
    }
  }

  /// Keep the key and let the figure try its voice. No key removes the last one.
  private func changeVoiceKey(_ key: String?) {
    let text = AppText(runtime.settings.language)
    do {
      if let key { try VoiceKeychain.save(key) } else { try VoiceKeychain.remove() }
      runtime.useVoiceKey(key)
      if key != nil {
        runtime.tryVoice(text("Hello! This is my voice."), problem: text("The voice does not work"))
      }
    } catch { NSAlert(error: error).runModal() }
  }

  private func press(_ code: UInt16, flags: NSEvent.ModifierFlags, repeated: Bool) -> Bool {
    guard window.isKey, let args = focused?.match(code, flags: flags) else { return false }
    if !repeated { runtime.run(args) }
    return true
  }

  func performCommand(_ args: [String]) {
    runtime.run(args)
  }

  private func ask(about addons: [AddonManifest], answer: @escaping @MainActor (Bool) -> Void) {
    window.ask(about: addons, AppText(runtime.settings.language), answer: answer)
  }

  private func present(_ state: StageState) {
    if shown != runtime.settings || listed != runtime.addons {
      if shown != nil { unlockVoice() }
      (shown, listed) = (runtime.settings, runtime.addons)
      focused = try? FocusedKeys(runtime.settings.shortcuts.local)
      menu.update(runtime.settings, addons: runtime.addons)
    }
    window.stage.show(state)
    menu.isListening = state.microphone == true
    microphone.listen(state.microphone == true)
  }

  private func report(_ failure: Microphone.Failure) {
    let text = AppText(runtime.settings.language)
    let reason =
      switch failure {
      case .denied: text("Allow it in System Settings under Privacy & Security → Microphone.")
      case .missing: text("macOS found no microphone or lost it.")
      }
    runtime.microphoneFailed(reason)
  }

  /// Quit after the reply has reached the client that asked for it.
  private func perform(_ command: AvatarCommand) {
    switch command {
    case .activate: window.activate()
    case .askForVoiceKey:
      window.askForVoiceKey(AppText(runtime.settings.language)) { [weak self] in
        self?.changeVoiceKey($0)
      }
    case .quit:
      Task {
        window.withdrawQuestion()
        NSApp.terminate(nil)
      }
    default: break
    }
  }

  func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool
  {
    if !flag { window.activate() }
    return false
  }

  func applicationDidBecomeActive(_ notification: Notification) { tiling.refresh() }

  func applicationWillTerminate(_ notification: Notification) {
    tiling.stop()
    microphone.listen(false)
    if let monitor { NSEvent.removeMonitor(monitor) }
    runtime.stop()
  }
}
