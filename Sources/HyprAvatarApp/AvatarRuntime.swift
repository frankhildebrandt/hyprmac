import Foundation
import HyprAvatarControl
import HyprConfig
import HyprIPC

/// Owns the scene, the control socket and the configuration. It needs neither a window nor WebKit.
@MainActor package final class AvatarRuntime {
  private let environment: AvatarEnvironment
  private let register: ([String: [String]]) throws -> Void
  private let present: (StageState) -> Void
  private let perform: (AvatarCommand) -> Void
  private let activity: () -> Message
  private let picture: @MainActor () async throws -> Data
  private let watcher = ConfigWatch()
  private var server: LocalServer?
  private var state: StageState?
  private var configError: String?
  private lazy var desk = AddonDesk(
    directory: environment.addons, confirm: confirm,
    changed: { [weak self] in self?.addonsChanged() })
  private let confirm: AddonConsent
  /// Ends the time of each visible notice.
  private var timers: [String: Task<Void, Never>] = [:]
  private var talking: Task<Void, Never>?
  private var photos: PictureStore { PictureStore(environment.root, .photos) }
  private var slides: PictureStore { PictureStore(environment.root, .slides) }
  package private(set) var settings = AvatarSettings()

  package var addons: [AddonManifest] { desk.sorted.map(\.manifest) }

  package init(
    environment: AvatarEnvironment, register: @escaping ([String: [String]]) throws -> Void,
    present: @escaping (StageState) -> Void, perform: @escaping (AvatarCommand) -> Void,
    activity: @escaping () -> Message, confirm: @escaping AddonConsent,
    picture: @escaping @MainActor () async throws -> Data
  ) {
    self.environment = environment
    self.register = register
    self.present = present
    self.perform = perform
    self.activity = activity
    self.confirm = confirm
    self.picture = picture
  }

  package func start() throws {
    server = try LocalServer(directory: environment.root) { [weak self] line in
      Wire.reply(line, commands: AvatarCommand.actions) { args in
        guard let self else { throw CommandError("HyprAvatar is stopping") }
        if args == [AvatarCommand.picture.rawValue] { return try self.savedPicture() }
        return try Wire.decode(DispatchQueue.main.sync { try Wire.encode(self.execute(args)) })
      }
    }
    try desk.load()
    do { try load() } catch { configError = error.localizedDescription }
    try show(saved() ?? settings.start(desk.addons))
    desk.ask()
    try watcher.start(environment.config) { [weak self] in
      _ = try? self?.execute([AvatarCommand.reload.rawValue])
    }
  }

  package func stop() {
    watcher.stop()
    for timer in timers.values { timer.cancel() }
    talking?.cancel()
    server?.stop()
    server = nil
  }

  @discardableResult
  package func execute(_ args: [String]) throws -> Message {
    guard var next = state else { throw CommandError("HyprAvatar is not ready") }
    let command = try AvatarCommand.validated(args)
    switch command {
    case .status: return try status(next)
    case .activate, .quit: perform(command)
    case .reload: try reload()
    case .resetScene: try show(settings.start(desk.addons))
    case .setPhoto:
      let patch = try PhotoPatch(args[1])
      next.photo = try patch.applied(to: next.photo, source: patch.file.map(photos.take))
      show(next)
    case .removePhoto:
      next.photo = nil
      show(next)
    case .setDisplay:
      let patch = try DisplayPatch(args[1])
      next.display = try patch.applied(
        to: next.display, source: patch.file.map(slides.take), side: next.freeSide)
      show(next)
    case .removeDisplay:
      next.display = nil
      show(next)
    case .openDeck: return try turn(&next, to: open(args[1], side: next.freeSide))
    case .goDeck:
      guard var deck = next.deck else {
        throw CommandError("There is no deck. Start one with avatar.deck.open.")
      }
      try deck.go(args[1])
      return turn(&next, to: deck)
    case .closeDeck:
      (next.deck, next.display) = (nil, nil)
      show(next)
    case .setNotice:
      let notice = try next.notify(NoticePatch(args[1]))
      show(next)
      expire(notice)
      return ["accepted": true, "notice": notice.id]
    case .say: return ["accepted": true, "seconds": say(args[1], on: &next)]
    case .silence:
      next.speech = nil
      show(next)
    case .listAddons: return try desk.list(on: [next.figure.addon, next.place.addon])
    case .listProps: return try desk.props(on: next.props)
    case .installAddon: return try desk.install(args[1])
    case .removeAddon: try desk.remove(args[1])
    case .picture: throw CommandError("A picture is only available over the socket")
    case .setScene, .light, .gesture, .effect, .move, .turn, .camera, .use, .setProp, .removeProp,
      .callProp,
      .callAddon, .removeNotice:
      try next.apply(args, lights: settings.lights, addons: desk.addons)
      show(next)
    }
    return ["accepted": true]
  }

  private func open(_ plan: String, side: Display.Side) throws -> Deck {
    let plan = try DeckPlan(plan)
    return try plan.deck(
      pages: plan.document.map(slides.takePages) ?? [], side: side, picture: slides.take)
  }

  /// Show the current slide of the deck and tell what belongs to it. A new slide also starts its show.
  private func turn(_ next: inout StageState, to deck: Deck) -> Message {
    if deck.opensSlide(after: next.deck) {
      deck.slide.gesture.map { next.play($0) }
      deck.slide.effect.map { next.play($0) }
    }
    (next.deck, next.display) = (deck, deck.display)
    show(next)
    return deck.summary.merging(["accepted": true]) { $1 }
  }

  /// The speech leaves the state when it is over. Returns its length in seconds.
  private func say(_ text: String, on next: inout StageState) -> Double {
    let speech = Speech(text, after: next.speech)
    next.speech = speech
    show(next)
    talking?.cancel()
    talking = Task { [weak self] in
      try? await Task.sleep(for: .seconds(speech.seconds))
      guard !Task.isCancelled, let self, var next = self.state, next.speech == speech else {
        return
      }
      next.speech = nil
      self.show(next)
    }
    return speech.seconds
  }

  private func expire(_ notice: Notice) {
    timers.removeValue(forKey: notice.id)?.cancel()
    guard notice.seconds > 0 else { return }
    timers[notice.id] = Task { [weak self] in
      try? await Task.sleep(for: .seconds(notice.seconds))
      guard !Task.isCancelled, let self, var next = self.state, next.dismiss(notice.id) else {
        return
      }
      self.show(next)
    }
  }

  func savePicture() async throws -> String {
    try await picture().write(to: environment.picture, options: .atomic)
    return environment.picture.path
  }

  private func show(_ next: StageState) {
    state = next
    present(next)
    save(next)
    photos.keep(only: Set([next.photo?.source].compactMap(\.self)))
    slides.keep(only: next.slides)
  }

  /// The scene from the last run. A damaged or outdated file is ignored.
  private func saved() -> StageState? {
    guard let data = try? Data(contentsOf: environment.scene),
      var state = try? JSONDecoder().decode(StageState.self, from: data)
    else { return nil }
    state.restore(settings.lights, desk.addons)
    if let photo = state.photo, !photos.contains(photo.source) { state.photo = nil }
    if let slide = state.display, slide.card == nil, !slides.contains(slide.source) {
      state.display = nil
    }
    if let deck = state.deck,
      !deck.slides.allSatisfy({ $0.display.card != nil || slides.contains($0.display.source) })
    {
      state.deck = nil
    }
    return state
  }

  private func save(_ state: StageState) {
    do { try JSONEncoder().encode(state).write(to: environment.scene, options: .atomic) } catch {
      NSLog("%@", error.localizedDescription)
    }
  }

  /// Keep the previous configuration unless every declaration and shortcut works.
  private func load() throws {
    let candidate = try AvatarSettings.read(environment.config, addons: desk.addons)
    if environment.registerGlobalShortcuts { try register(candidate.shortcuts.global) }
    settings = candidate
    configError = nil
  }

  /// An edited light becomes visible at once if the stage is using it.
  private func reload() throws {
    let previous = settings.lights
    do { try load() } catch {
      configError = error.localizedDescription
      throw error
    }
    guard var next = state else { return }
    if let light = next.light, let room = try? settings.lights.room(light),
      room != (try? previous.room(light))
    {
      try next.apply([AvatarCommand.light.rawValue, light], lights: settings.lights)
    }
    show(next)
  }

  /// A configuration may have waited for the add-on that has just arrived.
  private func addonsChanged() {
    do { try load() } catch { configError = error.localizedDescription }
    guard var next = state else { return }
    next.refresh(desk.addons)
    show(next)
  }

  private func status(_ state: StageState) throws -> Message {
    var message = activity()
    message["scene"] = try state.message()
    message["lights"] = settings.lights.names
    message["configError"] = configError
    message["pendingAddons"] = desk.pending.isEmpty ? nil : desk.pending
    return message
  }
}
