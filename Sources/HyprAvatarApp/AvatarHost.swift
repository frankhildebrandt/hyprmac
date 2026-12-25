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
  private let files: URL
  private let window: AvatarWindow
  private let studio: FilmStudio
  private lazy var console = Console { [weak self] in self?.runtime.run($0, failed: $1) }
  private lazy var consoleWindow = ConsoleWindow(
    console, remembersFrame: environment.session == nil,
    close: { [weak self] in self?.runtime.run([AvatarCommand.console.rawValue, "off"]) })
  private var monitor: Any?
  private var shown: AvatarSettings?
  /// The services whose key somebody has looked up.
  private var unlocked: Set<VoiceService> = []
  private let keychain = DispatchQueue(label: "keychain", qos: .userInitiated)
  private var speaking: VoiceCast?
  private var focused: FocusedKeys?
  private let loudspeaker = Loudspeaker()
  private lazy var menu = AvatarMenu(
    sections: { [weak self] in self?.runtime.actions.map(MenuSection.all) ?? [] },
    send: { [weak self] in self?.choose($0) })
  private lazy var microphone = Microphone(
    heard: { [weak self] in self?.window.stage.hear($0) },
    failed: { [weak self] in self?.report($0) })
  private lazy var tiling = WindowTiling(session: environment.session) { [weak self] in
    self?.window.applyTiles($0)
    self?.consoleWindow.applyTiles($0)
  }
  private let codex = CodexClient()
  private lazy var runtime = AvatarRuntime(
    environment: environment, stage: files,
    voice: VoiceDesk(send: Connection.send, sound: codex.call, listen: WordListener.hear),
    ownVoices: OwnVoices(file: environment.ownVoices, sound: codex.call),
    service: { try WorkTool().ask($0, $1) },
    play: { [weak self] in self?.loudspeaker.play($0) },
    register: { [weak self] in try self?.keys.replace($0) },
    present: { [weak self] in self?.present($0) }, perform: { [weak self] in self?.perform($0) },
    activity: { [weak self] in self?.window.activity ?? [:] },
    confirm: { [weak self] in self?.ask(about: $0, answer: $1) },
    picture: { [weak self] in
      guard let self else { throw CommandError("HyprAvatar is stopping") }
      return try await self.window.stage.picture()
    }, shoot: studio.make, takeTools: .macOS)

  init(environment: AvatarEnvironment, files: URL) {
    self.environment = environment
    self.files = files
    studio = FilmStudio(files: files, addons: environment.addons, pictures: environment.root)
    window = AvatarWindow(
      files: files, addons: environment.addons, pictures: environment.root,
      betterCam: environment.session == nil ? LiveCamera.betterCam : nil,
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
    window.stage.failed = { [weak self] in self?.console.report($0) }
    for feed in [window.stage.camera, window.stage.face] {
      feed.changed = { [weak self] in self?.runtime.cameraChanged($0) }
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
  /// ask, until a reload finds it gone or another voice needs another key.
  private func unlockVoice() {
    guard environment.session == nil else { return }
    for service in runtime.neededServices
    where runtime.settings.voiceKeys[service] == nil && unlocked.insert(service).inserted {
      unlock(service)
    }
  }

  private func unlock(_ service: VoiceService) {
    runtime.useVoiceKey(.requested, for: service)
    keychain.async { [weak self] in
      let key: VoiceKey?
      do { key = try VoiceKeychain.load(service).map(VoiceKey.known) } catch {
        key = .unreadable(error.localizedDescription)
      }
      DispatchQueue.main.async { self?.runtime.keychainAnswered(key, for: service) }
    }
  }

  /// Whoever chooses a voice in the menu wants to hear it, as soon as the keychain has answered.
  private func choose(_ args: [String]) {
    runtime.run(args)
    guard args.first == AvatarCommand.setVoice.rawValue else { return }
    keychain.async { [weak self] in DispatchQueue.main.async { self?.introduceVoice() } }
  }

  /// A model without its key asks for it.
  private func introduceVoice() {
    if runtime.lacksVoiceKey {
      runtime.run([AvatarCommand.askForVoiceKey.rawValue])
    } else {
      tryVoice()
    }
  }

  /// Keep the key and let the figure try its voice. No key removes the last one.
  private func changeVoiceKey(_ key: String?, for service: VoiceService) {
    do {
      if let key {
        try VoiceKeychain.save(key, for: service)
      } else {
        try VoiceKeychain.remove(service)
      }
      runtime.enterVoiceKey(key, for: service)
      if key != nil, runtime.voice?.service == service { tryVoice() }
    } catch { NSAlert(error: error).runModal() }
  }

  /// The figure introduces itself in the language of its voice, if the app knows that language.
  private func tryVoice() {
    let code = runtime.voice?.language.prefix { $0 != "-" }
    let language = code.flatMap { AppLanguage(rawValue: String($0)) }
    runtime.tryVoice(
      AppText(language ?? runtime.settings.language)("Hello! This is my voice."),
      problem: AppText(runtime.settings.language)("The voice does not work"))
  }

  private func press(_ code: UInt16, flags: NSEvent.ModifierFlags, repeated: Bool) -> Bool {
    guard window.isKey || consoleWindow.takesShortcuts,
      let args = focused?.match(code, flags: flags)
    else { return false }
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
    if shown != runtime.settings || speaking != runtime.cast {
      if shown != nil { unlockVoice() }
      (shown, speaking) = (runtime.settings, runtime.cast)
      focused = try? FocusedKeys(runtime.settings.shortcuts.local)
      NSApp.mainMenu = menu.bar()
    }
    window.stage.show(state)
    console.stage = runtime.actions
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

  /// Commands that need a window or the app itself. The Task lets the reply to quit reach its client first.
  private func perform(_ command: AvatarCommand) {
    switch command {
    case .activate: window.activate()
    case .console: runtime.isConsoleOpen ? consoleWindow.show() : consoleWindow.hide()
    case .askForVoiceKey:
      let service = runtime.askedService
      window.askForVoiceKey(AppText(runtime.settings.language), of: service) { [weak self] in
        self?.changeVoiceKey($0, for: service)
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
