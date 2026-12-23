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
  private let voice: VoiceDesk
  /// Without a sound it only stops the last one.
  private let play: @MainActor (Data?) -> Void
  private let watcher = ConfigWatch()
  private var server: LocalServer?
  private var state: StageState?
  private var configError: String?
  private lazy var desk = AddonDesk(
    directory: environment.addons, confirm: confirm,
    changed: { [weak self] in self?.addonsChanged() })
  private let confirm: AddonConsent
  /// They end notices and speeches and turn the pages of a deck that plays by itself.
  private let timers = Timers()
  private let files: FileDesk
  private var scene: SavedScene { SavedScene(url: environment.scene) }
  package private(set) var settings = AvatarSettings()

  package var addons: [AddonManifest] { desk.sorted.map(\.manifest) }

  package init(
    environment: AvatarEnvironment, voice: VoiceDesk, play: @escaping @MainActor (Data?) -> Void,
    register: @escaping ([String: [String]]) throws -> Void,
    present: @escaping (StageState) -> Void, perform: @escaping (AvatarCommand) -> Void,
    activity: @escaping () -> Message, confirm: @escaping AddonConsent,
    picture: @escaping @MainActor () async throws -> Data
  ) {
    self.environment = environment
    self.voice = voice
    self.play = play
    files = FileDesk(environment)
    self.register = register
    self.present = present
    self.perform = perform
    self.activity = activity
    self.confirm = confirm
    self.picture = picture
  }

  package func start() throws {
    let (files, voice) = (files, voice)
    server = try LocalServer(directory: environment.root) { [weak self] line in
      Wire.reply(line, commands: AvatarCommand.actions) { args in
        guard let self else { throw CommandError("HyprAvatar is stopping") }
        if args == [AvatarCommand.picture.rawValue] { return try self.savedPicture() }
        let start = ContinuousClock.now
        let args = try files.prepare(args)
        try voice.prepare(
          AvatarCommand.words(args), patience: .seconds(4) - (ContinuousClock.now - start))
        return try Wire.decode(DispatchQueue.main.sync { try Wire.encode(self.execute(args)) })
      }
    }
    try desk.load()
    do { try load() } catch { configError = error.localizedDescription }
    try show(
      scene.load(settings.lights, desk.addons, files) ?? settings.start(desk.addons))
    voice.fetch(state?.deck?.words ?? [])
    desk.ask()
    try watcher.start(environment.config) { [weak self] in
      _ = try? self?.execute([AvatarCommand.reload.rawValue])
    }
  }

  package func stop() {
    watcher.stop()
    timers.cancelAll()
    play(nil)
    server?.stop()
    server = nil
  }

  /// For the menu and shortcuts. Files and the voice arrive in the background, so that the stage goes on meanwhile.
  package func run(_ args: [String]) {
    let words = AvatarCommand.words(args)
    guard AvatarCommand.mayBringFiles(args) || !words.isEmpty else {
      return log { try execute(args) }
    }
    let (files, voice) = (files, voice)
    DispatchQueue.global(qos: .userInitiated).async { [weak self] in
      let ready = Result {
        let args = try files.prepare(args, patience: .seconds(600))
        try voice.prepare(AvatarCommand.words(args), patience: .seconds(60))
        return args
      }
      DispatchQueue.main.async { self?.log { try self?.execute(ready.get()) } }
    }
  }

  /// The user has entered a key, or the app has found it. An open talk gets its voice at once.
  package func useVoiceKey(_ key: String?) {
    voice.unlock(key)
    voice.fetch(state?.deck?.words ?? [])
  }

  /// Say something with a new key. If that fails, a notice names the reason.
  package func tryVoice(_ greeting: String, problem: String) {
    let voice = voice
    DispatchQueue.global(qos: .userInitiated).async { [weak self] in
      try? voice.prepare([greeting], patience: .seconds(20))
      DispatchQueue.main.async {
        self?.log {
          guard let failure = voice.failure else {
            return try self?.execute([AvatarCommand.say.rawValue, greeting])
          }
          let notice = try Wire.encode(["title": problem, "text": failure, "kind": "error"])
          return try self?.execute([AvatarCommand.setNotice.rawValue, notice])
        }
      }
    }
  }

  private func log(_ work: () throws -> Message?) {
    do { _ = try work() } catch { NSLog("%@", error.localizedDescription) }
  }

  @discardableResult
  package func execute(_ args: [String]) throws -> Message {
    guard var next = state else { throw CommandError("HyprAvatar is not ready") }
    let args = try TalkFile.expanded(args)
    let command = try AvatarCommand.validated(args)
    switch command {
    case .status: return try status(next)
    case .activate, .askForVoiceKey, .quit: perform(command)
    case .reload: try reload()
    case .resetScene: try show(settings.start(desk.addons))
    case .setPhoto:
      let patch = try PhotoPatch(args[1])
      let photo = try patch.applied(to: next.photo, source: patch.file.map(files.photos.take))
      next.keep { $0.photo = photo }
      show(next)
    case .removePhoto:
      next.keep { $0.photo = nil }
      show(next)
    case .setDisplay:
      let patch = try DisplayPatch(args[1])
      next.show(
        try patch.applied(
          to: next.display, sources: patch.files.map(files.slides.take), side: next.freeSide),
        timer: patch.hasCard ? .againWhenOver : .goesOn)
      show(next)
    case .removeDisplay:
      next.show(nil)
      show(next)
    case .openDeck:
      return try begin(open(args[1], side: next.freeSide), on: &next)
    case .goDeck:
      guard var deck = next.deck else {
        throw CommandError("There is no deck. Start one with avatar.deck.open.")
      }
      let last = deck.index
      let isNew = try deck.go(args[1])
      if isNew { next.prepare(deck, after: last, lights: settings.lights, addons: desk.addons) }
      return turn(&next, to: deck, isNew: isNew)
    case .closeDeck:
      timers.cancel("deck")
      next.close(desk.addons)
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
    case .setScene, .light, .gesture, .mood, .effect, .move, .turn, .camera, .use, .setProp,
      .removeProp,
      .callProp,
      .callAddon, .removeNotice:
      try next.keep { try $0.apply(args, lights: settings.lights, addons: desk.addons) }
      show(next)
    }
    return ["accepted": true]
  }

  private func open(_ plan: String, side: Display.Side) throws -> Deck {
    let plan = try DeckPlan(plan)
    var deck = try plan.deck(
      pages: plan.document.map(files.slides.takePages) ?? [], side: side, picture: files.slides.take
    )
    if plan.start > 1 { try deck.go(String(plan.start)) }
    return deck
  }

  /// A talk that plays by itself also tells its length, because nobody has to turn its pages.
  private func begin(_ deck: Deck, on next: inout StageState) -> Message {
    let problems = next.rehearse(deck, lights: settings.lights, addons: desk.addons)
    next.open(desk.addons)
    next.prepare(deck, after: -1, lights: settings.lights, addons: desk.addons)
    var reply = turn(&next, to: deck, isNew: true)
    reply["problems"] = problems.isEmpty ? nil : problems
    reply["seconds"] = deck.isPlaying ? (deck.length(voice.lengths) + Deck.farewell).rounded() : nil
    return reply
  }

  /// The time of the current slide is over. After the last one the talk ends.
  func playOn() {
    let isOver = state?.deck?.isAtEnd == true
    _ = try? execute(
      isOver ? [AvatarCommand.closeDeck.rawValue] : [AvatarCommand.goDeck.rawValue, "next"])
  }

  /// Show the current slide of the deck and tell what belongs to it. A new slide also starts its show.
  private func turn(_ next: inout StageState, to deck: Deck, isNew: Bool) -> Message {
    var problems: [String] = []
    if isNew {
      problems = next.direct(
        deck.slide.commands ?? [], lights: settings.lights, addons: desk.addons)
      let visible = state?.notices ?? []
      next.notices?.filter { !visible.contains($0) }.forEach(expire)
      if deck.slide.say == nil, next.deck?.slide.say != nil { next.speech = nil }
      deck.slide.gesture.map { next.play($0) }
      deck.slide.effect.map { next.play($0) }
    }
    let hasOwnCard = isNew && deck.display.card != next.display?.card
    next.deck = deck
    next.show(
      deck.display,
      timer: hasOwnCard ? .again : isNew && deck.isAtFirstSlide ? .againWhenOver : .goesOn)
    if isNew, let text = deck.slide.say { say(text, on: &next) } else { show(next) }
    if deck.isPlaying {
      timers.set("deck", after: deck.duration(voice.lengths)) { [weak self] in self?.playOn() }
    } else {
      timers.cancel("deck")
    }
    var reply = deck.summary.merging(["accepted": true]) { $1 }
    reply["problems"] = problems.isEmpty ? nil : problems
    return reply
  }

  /// The words follow the sound if there is one. The speech leaves the state when it is over, a moment later,
  /// because the sound starts after the state has arrived. Returns its length in seconds.
  @discardableResult
  private func say(_ text: String, on next: inout StageState) -> Double {
    let speech = Speech(
      text, after: next.speech, lengths: voice.lengths, words: voice.words)
    next.speech = speech
    show(next)
    play(voice.sound(of: text)?.wav)
    change("speech", after: speech.seconds + 0.3) { $0.speech = nil }
    return speech.seconds
  }

  private func expire(_ notice: Notice) {
    let name = "notice " + notice.id
    guard notice.seconds > 0 else { return timers.cancel(name) }
    change(name, after: notice.seconds) { _ = $0.dismiss(notice.id) }
  }

  /// A pulse runs through the room at the end of a countdown that is still going on.
  private func watch(_ timer: Countdown?) {
    guard let seconds = timer?.ends.timeIntervalSinceNow, seconds > 0 else {
      return timers.cancel("timer")
    }
    change("timer", after: seconds) { $0.play(.pulse) }
  }

  /// Change the state that the stage has at that time.
  private func change(
    _ name: String, after seconds: Double, _ edit: @escaping (inout StageState) -> Void
  ) {
    timers.set(name, after: seconds) { [weak self] in
      guard let self, var next = self.state else { return }
      edit(&next)
      self.show(next)
    }
  }

  /// The stage has built an add-on and knows its size.
  package func measured(_ source: String, _ box: Box) {
    guard var next = state else { return }
    next.keep { $0.measure(source, box) }
    if next != state { show(next) }
  }

  func savePicture() async throws -> String {
    try await picture().write(to: environment.picture, options: .atomic)
    return environment.picture.path
  }

  private func show(_ next: StageState) {
    if next.timer != state?.timer { watch(next.timer) }
    if next.speech == nil, state?.speech != nil { play(nil) }
    state = next
    present(next)
    scene.save(next)
    files.photos.keep(only: next.photos)
    files.slides.keep(only: next.slides)
  }

  /// Keep the previous configuration unless every declaration and shortcut works.
  private func load() throws {
    let candidate = try AvatarSettings.read(environment.config, addons: desk.addons)
    if environment.registerGlobalShortcuts { try register(candidate.shortcuts.global) }
    settings = candidate
    voice.use(candidate.voice)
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
    voice.fetch(next.deck?.words ?? [])
  }

  /// A configuration may have waited for the add-on that has just arrived.
  private func addonsChanged() {
    do { try load() } catch { configError = error.localizedDescription }
    guard var next = state else { return }
    next.refresh(desk.addons)
    show(next)
  }

  private var voiceStatus: Message? {
    guard let name = settings.voice?.name else { return nil }
    var message: Message = ["name": name, "hasKey": voice.hasKey]
    message["error"] = voice.failure
    return message
  }

  private func status(_ state: StageState) throws -> Message {
    var message = activity()
    message["scene"] = try state.message()
    message["overlaps"] = state.overlaps.isEmpty ? nil : state.overlaps
    message["lights"] = settings.lights.names
    message["voice"] = voiceStatus
    message["configError"] = configError
    message["pendingAddons"] = desk.pending.isEmpty ? nil : desk.pending
    return message
  }
}
