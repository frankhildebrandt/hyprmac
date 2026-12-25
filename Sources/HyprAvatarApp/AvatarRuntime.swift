import Foundation
import HyprAvatarControl
import HyprConfig
import HyprIPC

/// Owns the scene, the control socket and the configuration. It needs neither a window nor WebKit.
@MainActor final class AvatarRuntime {
  private let environment: AvatarEnvironment
  /// The folder of the page, which also holds the add-ons of the app.
  private let stage: URL
  private let register: ([String: [String]]) throws -> Void
  private let present: (StageState) -> Void
  private let perform: (AvatarCommand) -> Void
  private let activity: () -> Message
  private let picture: @MainActor () async throws -> Data
  private let voices: VoiceDesk
  private let ownVoices: OwnVoices
  private let elevenVoices: SavedVoices
  /// The keys from the keychain or the menu.
  private var enteredKeys: [VoiceService: VoiceKey] = [:]
  private let service: WorkSource.Service
  /// Asks for the project that the scene names.
  private var watch: ProjectWatch?
  /// Without a sound it only stops the last one.
  private let play: @MainActor (Data?) -> Void
  private let watcher = ConfigWatch()
  private var server: LocalServer?
  /// Missing until the first scene is there.
  private(set) var director: Director?
  private var state: StageState? { director?.state }
  private var configError: String?
  private lazy var desk = AddonDesk(
    directory: environment.addons, bundled: StageFiles.bundledAddons(of: stage), confirm: confirm,
    changed: { [weak self] in self?.addonsChanged() },
    failed: { [weak self] addon, reason in
      guard let self else { return }
      let title = AppText(settings.language)("The add-on “%@” could not be installed", addon.name)
      notify(.error, title, reason)
    })
  private let confirm: AddonConsent
  private let timers = Timers()
  private let shoot: FilmShoot
  private lazy var films = FilmDesk(
    shoot: shoot,
    ended: { [weak self] in
      self?.announce($0, $1)
    })
  private let takeTools: TakeTools
  private lazy var takes = TakeDesk(
    addons: desk, tools: takeTools,
    ended: { [weak self] name, error in
      guard let self else { return }
      let text = AppText(settings.language)
      let title =
        error == nil ? text("The recording is ready") : text("The recording could not be prepared")
      notify(error == nil ? .success : .error, title, error ?? name, id: "take")
    })
  private let files: FileDesk
  private var scene: SavedScene { SavedScene(url: environment.scene) }
  private(set) var settings = AvatarSettings()
  /// The window follows this, also when the user closes it. It stays closed after a restart.
  private(set) var isConsoleOpen = false

  /// The service whose key the window asks for.
  private(set) var askedService = VoiceService.cloud

  /// Who speaks at the moment. Missing if the figure stays silent.
  var voice: Voice? { cast?.voice }

  /// The voices of all figures. Missing until the first scene is there.
  var cast: VoiceCast? { state.map(cast) }

  /// The services whose keys the app uses. Without an account at ElevenLabs macOS has nothing to ask for it.
  var neededServices: Set<VoiceService> {
    Set(cast?.all.compactMap(\.service) ?? [])
      .union(
        elevenVoices.isConnected || settings.voiceKeys[.elevenLabs] != nil ? [.elevenLabs] : [])
  }

  /// A key that the app only cannot read is not missing.
  var lacksVoiceKey: Bool { voices.outlook().withoutKey != nil }

  var addons: [AddonManifest] { desk.sorted.map(\.manifest) }

  /// Missing until the first scene is there.
  var actions: StageActions? {
    state.map {
      StageActions(
        state: $0, settings: settings, addons: addons, voice: voice,
        ownVoiceList: ownVoices.saved.list, elevenVoiceList: elevenVoices.list,
        isExporting: films.isRunning, isConsoleOpen: isConsoleOpen)
    }
  }

  init(
    environment: AvatarEnvironment, stage: URL, voice: VoiceDesk,
    ownVoices: OwnVoices,
    service: @escaping WorkSource.Service,
    play: @escaping @MainActor (Data?) -> Void,
    register: @escaping ([String: [String]]) throws -> Void,
    present: @escaping (StageState) -> Void, perform: @escaping (AvatarCommand) -> Void,
    activity: @escaping () -> Message, confirm: @escaping AddonConsent,
    picture: @escaping @MainActor () async throws -> Data, shoot: @escaping FilmShoot,
    takeTools: TakeTools
  ) {
    self.environment = environment
    self.stage = stage
    voices = voice
    self.ownVoices = ownVoices
    elevenVoices = SavedVoices(file: environment.elevenVoices, fetch: voice.elevenVoices)
    self.service = service
    self.play = play
    files = FileDesk(environment)
    self.register = register
    self.present = present
    self.perform = perform
    self.activity = activity
    self.confirm = confirm
    self.picture = picture
    self.shoot = shoot
    self.takeTools = takeTools
  }

  func start() throws {
    let (files, voice, accounts) = (files, voices, [ownVoices.saved, elevenVoices])
    server = try LocalServer(directory: environment.root) { [weak self] line in
      Wire.reply(line, commands: AvatarCommand.actions, app: .avatar) { args in
        guard let self else { throw CommandError("HyprAvatar is stopping") }
        if args == [AvatarCommand.picture.rawValue] { return try self.savedPicture() }
        let start = ContinuousClock.now
        if args == [AvatarCommand.listVoices.rawValue] {
          for account in accounts { account.load() }
          for account in accounts { account.wait(until: start + .seconds(4)) }
        }
        let args = try files.prepare(args)
        try voice.prepare(
          AvatarCommand.words(args), patience: .seconds(4) - (ContinuousClock.now - start))
        return try Wire.decode(DispatchQueue.main.sync { try Wire.encode(self.execute(args)) })
      }
    }
    try desk.load()
    do { try load() } catch { configError = error.localizedDescription }
    var first = try scene.load(settings.lights, desk.addons, files) ?? settings.start(desk.addons)
    first.keepWatch(of: settings.watches)
    direct(first)
    desk.ask()
    try watcher.start(environment.config) { [weak self] in
      _ = try? self?.execute([AvatarCommand.reload.rawValue])
    }
  }

  func stop() {
    watcher.stop()
    watch?.stop()
    timers.cancelAll()
    films.stop()
    takes.stop()
    play(nil)
    server?.stop()
    server = nil
  }

  /// For the menu, the console and shortcuts. Files and the voice arrive in the background, so that the stage goes on
  /// meanwhile. failed gets the reason if the command does not work.
  func run(
    _ args: [String], failed: @escaping @MainActor (String) -> Void = { _ in }
  ) {
    let words = AvatarCommand.words(args)
    if args == [AvatarCommand.listVoices.rawValue] {
      ownVoices.saved.load()
      return loadElevenVoices()
    }
    guard AvatarCommand.mayBringFiles(args) || !words.isEmpty else {
      return attempt(args, failed) { try execute(args) }
    }
    let (files, voice) = (files, voices)
    DispatchQueue.global(qos: .userInitiated).async { [weak self] in
      let ready = Result {
        let args = try files.prepare(args, patience: .seconds(600))
        try voice.prepare(AvatarCommand.words(args), patience: .seconds(60))
        return args
      }
      DispatchQueue.main.async { self?.attempt(args, failed) { try self?.execute(ready.get()) } }
    }
  }

  /// The user has entered a key, or macOS asks whether the app may read it. An open talk gets its voice at once.
  func useVoiceKey(_ key: VoiceKey?, for service: VoiceService) {
    enteredKeys[service] = key
    unlockVoice()
    voices.fetch(state?.words ?? [])
  }

  /// The user has entered or removed a key. One for ElevenLabs shows which voices there are.
  func enterVoiceKey(_ key: String?, for service: VoiceService) {
    useVoiceKey(key.map(VoiceKey.known), for: service)
    guard key != nil, service == .elevenLabs else { return }
    elevenVoices.connect()
    loadElevenVoices()
  }

  /// Without the voices their menu stays empty, so a notice names the reason. Whoever does not use ElevenLabs gets none.
  private func loadElevenVoices() {
    guard neededServices.contains(.elevenLabs) else { return }
    let title = AppText(settings.language)("The voices could not be loaded")
    elevenVoices.load { [weak self] reason in
      DispatchQueue.main.async { self?.notify(.error, title, reason, id: "voices") }
    }
  }

  /// The keychain may answer late. A key that the user has entered or removed meanwhile counts.
  func keychainAnswered(_ key: VoiceKey?, for service: VoiceService) {
    guard enteredKeys[service] == .requested else { return }
    useVoiceKey(key, for: service)
  }

  /// A key in the configuration goes first.
  private func unlockVoice() {
    voices.unlock(enteredKeys.merging(settings.voiceKeys.mapValues(VoiceKey.known)) { $1 })
  }

  /// Say something with a new key. If that fails, a notice names the reason. The usual patience is longer than that of
  /// every request.
  func tryVoice(
    _ greeting: String, problem: String, patience: Duration = .seconds(75)
  ) {
    let voice = voices
    let late = AppText(settings.language)("The voice did not answer in time. Try again later.")
    DispatchQueue.global(qos: .userInitiated).async { [weak self] in
      let isLate = (try? voice.prepare([Passage(greeting)], patience: patience)) == nil
      DispatchQueue.main.async {
        guard let self else { return }
        if let reason = voice.outlook().failure ?? (isLate ? late : nil) {
          self.notify(.error, problem, reason)
        } else {
          self.log { try self.execute([AvatarCommand.say.rawValue, greeting]) }
        }
      }
    }
  }

  /// Nobody reads the log. Whoever waits for an export learns from the stage that there will be none.
  private func attempt(
    _ args: [String], _ failed: (String) -> Void, _ work: () throws -> Message?
  ) {
    log {
      do { return try work() } catch {
        if args.first == AvatarCommand.exportFilm.rawValue {
          announce(nil, error.localizedDescription)
        }
        failed(error.localizedDescription)
        throw error
      }
    }
  }

  private func log(_ work: () throws -> Message?) {
    do { _ = try work() } catch { NSLog("%@", error.localizedDescription) }
  }

  @discardableResult
  func execute(_ args: [String]) throws -> Message {
    guard let director else { throw CommandError("HyprAvatar is not ready") }
    var next = director.state
    let args = try TalkFile.expanded(args)
    let command = try AvatarCommand.validated(args)
    switch command {
    case .status: return try status(next)
    case .askForVoiceKey:
      guard voice?.model != .sound else {
        throw CommandError(
          "An own voice needs no key. Codex speaks for it, so sign in with codex login.")
      }
      askedService = voice?.service ?? .cloud
      perform(command)
    case .connectVoices:
      askedService = VoiceService(rawValue: args[1]) ?? .cloud
      perform(.askForVoiceKey)
    case .activate, .quit: perform(command)
    case .reload: try reload()
    case .resetScene:
      var reset = try settings.start(desk.addons)
      next.show(nil)
      reset.projections = next.projections
      show(reset)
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
      director.show(
        try patch.applied(
          to: next.display, sources: patch.files.map(files.slides.take), side: next.freeSide),
        timer: patch.hasCard ? .againWhenOver : .goesOn, on: &next)
      show(next)
    case .removeDisplay:
      if next.showsWall { next.watch = nil }
      next.show(nil)
      show(next)
    case .watch:
      try next.watch(args[1], of: settings.watches)
      show(next)
    case .recap: try recap()
    case .openDeck:
      return try director.begin(open(DeckPlan(args[1]), side: next.freeSide))
    case .goDeck:
      return try director.go(args[1])
    case .closeDeck: director.close()
    case .exportFilm: return try film(FilmPlan(args[1]), from: next)
    case .cancelFilm: try films.cancel()
    case .setNotice:
      let notice = try director.notify(NoticePatch(args[1]))
      return ["accepted": true, "notice": notice.id]
    case .say: return say(args[1], on: next, director)
    case .listVoices:
      var list = VoiceList.message
      list["voice"] = voiceStatus(of: next.figure.addon)
      list["figures"] = cast(of: next).message
      list.merge(ownVoices.saved.message(as: "ownVoices")) { $1 }
      list.merge(elevenVoices.message(as: "elevenLabsVoices")) { $1 }
      return list
    case .setVoice:
      let patch = try VoicePatch(args[1])
      let figure = patch.figure ?? next.figure.addon
      guard figures.contains(figure) else {
        throw CommandError(
          "There is no figure \(figure). avatar.addon.list names the installed ones.")
      }
      let voice = patch.applied(to: next.voices?[figure] ?? settings.usualVoice(of: figure))
      next.voices = (next.voices ?? [:]).merging([figure: voice]) { $1 }
      show(next)
      var reply: Message = ["accepted": true]
      reply["voice"] = voiceStatus(of: figure)
      return reply
    case .createVoice: return try create(VoicePlan(args[1]), for: next.figure.addon)
    case .silence:
      next.speech = nil
      show(next)
    case .microphone:
      let isOn = SwitchMode(rawValue: args[1])?.applied(to: next.microphone == true) == true
      next.microphone = isOn ? true : nil
      show(next)
      return ["accepted": true, "on": isOn]
    case .mirror:
      let isOn = SwitchMode(rawValue: args[1])?.applied(to: next.mirror == true) == true
      next.mirror = isOn ? true : nil
      show(next)
      return ["accepted": true, "on": isOn]
    case .console:
      isConsoleOpen = SwitchMode(rawValue: args[1])?.applied(to: isConsoleOpen) == true
      perform(command)
      return ["accepted": true, "on": isConsoleOpen]
    case .listAddons:
      return try desk.list(
        on: [next.figure.addon, next.place.addon, next.design?.addon].compactMap(\.self))
    case .listProps: return try desk.props(on: next.props)
    case .installAddon: return try desk.install(args[1])
    case .removeAddon: try desk.remove(args[1])
    case .importTake:
      let plan = try TakePlan(args[1])
      let language = plan.language ?? (voice ?? settings.usualVoice(of: next.figure.addon)).language
      let id = try takes.start(plan, in: language)
      return [
        "accepted": true, "addon": id, "language": language,
        "note": "A notice tells when the figure is ready. Then show it with avatar.use.",
      ]
    case .readTake: return try recording(args[1]).message(of: args[1])
    case .picture: throw CommandError("A picture is only available over the socket")
    case .setScene, .light, .gesture, .mood, .effect, .move, .turn, .camera, .use, .setProp,
      .removeProp,
      .callProp,
      .callAddon, .removeNotice:
      let reply = try next.keep(args, lights: settings.lights, addons: desk.addons)
      show(next)
      return reply
    }
    return ["accepted": true]
  }

  private func open(_ plan: DeckPlan, side: Display.Side) throws -> Deck {
    if let design = plan.design, design != StageDesign.usual,
      desk.addons[design]?.manifest.kind != .design
    {
      throw CommandError(
        "There is no design \(design). avatar.addon.list names the installed ones.")
    }
    var deck = try plan.deck(
      pages: plan.document.map(files.slides.takePages) ?? [], side: side,
      transcript: plan.take.map { try recording($0).transcript }, picture: files.slides.take
    )
    if plan.start > 1 { try deck.go(String(plan.start)) }
    return deck
  }

  private func recording(_ id: String) throws -> TakeSound {
    guard let recording = desk.recording(id) else {
      throw CommandError(
        "\(id) is not the recording of a person. Make one with avatar.take.import.")
    }
    return recording
  }

  /// A film or PDF gets its own copy of the stage, so that the live one can go on.
  private func film(_ plan: FilmPlan, from state: StageState) throws -> Message {
    let stage = state.beforeTalk(settings.lights, desk.addons)
    guard
      let deck = try plan.deck.map({ try open($0, side: stage.freeSide) }) ?? state.deck
    else { throw CommandError("There is no talk. Open one or name it in deck.") }
    let shown = try deck.film(from: plan.deck == nil ? 1 : deck.index + 1)
    let talk = FilmTalk(
      deck: shown, stage: stage, voice: voices.forFilm(cast(of: stage), shown.words()),
      lights: settings.lights,
      addons: desk.addons, recording: desk.recording)
    guard plan.format != nil || !talk.pages.isEmpty else {
      throw CommandError("No slide of the talk has a display that a PDF could show")
    }
    if !plan.isCheck { try films.start(talk, plan) }
    var reply: Message = ["accepted": true]
    reply["file"] = plan.isCheck ? nil : plan.file
    let script = talk.script()
    reply["problems"] = script.problems.isEmpty ? nil : script.problems
    if plan.format == nil {
      reply["pages"] = talk.pages.count
    } else {
      reply["seconds"] = script.seconds.rounded()
    }
    return reply
  }

  /// How the export went. The notice goes to the live stage, never into a film.
  private func announce(_ file: URL?, _ error: String?) {
    let text = AppText(settings.language)
    let isPDF = file?.pathExtension.lowercased() == "pdf"
    let title = isPDF ? text("The slides are ready") : text("The film is ready")
    notify(
      error == nil ? .success : .error, error == nil ? title : text("The export failed"),
      error ?? file?.lastPathComponent ?? "", id: "film")
  }

  /// A notice of the app itself. The end of a long reason is left out, because nobody would see a rejected notice.
  private func notify(_ kind: Notice.Kind, _ title: String, _ text: String, id: String? = nil) {
    var notice: Message = [
      "title": title, "text": String(text.prefix(Notice.textLimit)), "kind": kind.rawValue,
    ]
    notice["id"] = id
    log { try execute([AvatarCommand.setNotice.rawValue, Wire.encode(notice)]) }
  }

  /// Saving takes longer than a client waits, so a notice tells how it went. The voice belongs to the figure that is
  /// on the stage now.
  private func create(_ plan: VoicePlan, for figure: String) throws -> Message {
    try ownVoices.create(plan) { [weak self] result in
      DispatchQueue.main.async { self?.created(result, for: figure) }
    }
    return [
      "accepted": true,
      "note":
        "A notice on the stage tells when the voice is ready. avatar.voice.list then names it.",
    ]
  }

  private func created(_ result: Result<OwnVoice, any Error>, for figure: String) {
    let text = AppText(settings.language)
    switch result {
    case .success(let voice):
      let choice = ["figure": figure, "voice": voice.id]
      log { try execute([AvatarCommand.setVoice.rawValue, Wire.encode(choice)]) }
      notify(.success, text("The new voice is ready"), voice.title, id: "voice")
    case .failure(let error):
      notify(
        .error, text("The voice could not be saved"), error.localizedDescription, id: "voice")
    }
  }

  /// The mode ends without a microphone. A notice names the reason, because macOS may answer long after the command.
  func microphoneFailed(_ reason: String) {
    let title = AppText(settings.language)("The microphone does not work")
    log { try execute([AvatarCommand.microphone.rawValue, "off"]) }
    notify(.error, title, reason, id: "microphone")
  }

  /// Without BetterCam the live figure is only an empty desk and no figure can mirror anybody, so a notice tells what is missing until pictures arrive.
  func cameraChanged(_ isThere: Bool) {
    let id = "live-camera"
    if isThere {
      guard state?.notices?.contains(where: { $0.id == id }) == true else { return }
      log { try execute([AvatarCommand.removeNotice.rawValue, id]) }
    } else {
      let text = AppText(settings.language)
      notify(
        .warning, text("The camera picture is missing"),
        text("Open BetterCam and choose your camera there."), id: id)
    }
  }

  /// The stage has built an add-on and knows its size.
  func measured(_ source: String, _ box: Box) {
    director?.measured(source, box)
  }

  func savePicture() async throws -> String {
    try await picture().write(to: environment.picture, options: .atomic)
    return environment.picture.path
  }

  private func show(_ next: StageState) { director?.show(next) }

  /// If the model leaves out the directions, the client learns how to change that.
  private func say(_ text: String, on stage: StageState, _ director: Director) -> Message {
    var reply: Message = ["accepted": true, "seconds": director.say(text, on: stage)]
    if let voice, !voice.model.followsDirections, Line.all(in: text).contains(where: \.isDirected) {
      reply["note"] =
        "\(voice.model.rawValue) follows no directions. avatar.voice.list names the models that do."
    }
    return reply
  }

  /// The built-in figure and all installed ones.
  private var figures: [String] {
    [StageSource.axo.addon] + addons.filter { $0.kind == .avatar }.map(\.id)
  }

  /// A voice that was chosen for a figure goes before the one in the configuration.
  private func cast(of state: StageState) -> VoiceCast {
    let voices = figures.map { ($0, state.voices?[$0] ?? settings.voice(of: $0)) }
    return VoiceCast(
      state.figure.addon, opening: state.opening?.figure.addon,
      voices: Dictionary(uniqueKeysWithValues: voices))
  }

  /// Every new state goes to the stage and into its file. Another voice or figure speaks an open talk anew.
  private func arrive(_ next: StageState) {
    if voices.use(cast(of: next), for: next.words) { voices.fetch(next.words) }
    present(next)
    scene.save(next)
    follow(next.watch)
    files.photos.keep(only: next.photos.union(films.photos))
    files.slides.keep(only: next.slides.union(films.slides))
  }

  /// Every scene decides anew which project is watched.
  private func follow(_ stage: StageWatch?) {
    guard stage?.project != watch?.plan.name else { return }
    watch?.stop()
    watch = settings.watches.first { $0.name == stage?.project }.map {
      ProjectWatch($0, text: AppText(settings.language), clock: timers, service: service) {
        [weak self] in self?.hang($0)
      }
    }
    watch?.start()
  }

  /// The talk begins as soon as its voice is there.
  private func recap() throws {
    guard let watch else {
      throw CommandError("Nobody watches a project. Choose one with avatar.watch.")
    }
    try run([AvatarCommand.openDeck.rawValue, Wire.encode(watch.recap())])
  }

  /// Show the work of the watched project.
  func hang(_ wall: Message) {
    guard var next = state else { return }
    log {
      try next.hang(wall)
      if next != state { show(next) }
      return nil
    }
  }

  private func direct(_ first: StageState) {
    director = Director(
      first, clock: timers, voice: voices,
      equipment: { [weak self] in
        (
          self?.settings.lights ?? LightTable(), self?.desk.addons ?? [:],
          { [weak self] in self?.desk.recording($0) }
        )
      },
      present: { [weak self] in self?.arrive($0) },
      play: { [weak self] in self?.play($0?.wav) })
    director?.start()
  }

  /// Keep the previous configuration unless every declaration and shortcut works.
  private func load() throws {
    let candidate = try AvatarSettings.read(environment.config, addons: desk.addons)
    if environment.registerGlobalShortcuts { try register(candidate.shortcuts.global) }
    settings = candidate
    unlockVoice()
    configError = nil
  }

  /// An edited light becomes visible at once if the stage is using it.
  private func reload() throws {
    let previous = settings
    do { try load() } catch {
      configError = error.localizedDescription
      throw error
    }
    guard var next = state else { return }
    watch?.stop()
    watch = nil
    next.keepWatch(of: settings.watches)
    if let light = next.light, let room = try? settings.lights.room(light),
      room != (try? previous.lights.room(light))
    {
      try next.apply([AvatarCommand.light.rawValue, light], lights: settings.lights)
    }
    next.voices = next.voices?.filter { figure, _ in
      settings.voice(of: figure) == previous.voice(of: figure)
    }
    show(next)
    voices.fetch(next.words)
  }

  /// A configuration may have waited for the add-on that has just arrived.
  private func addonsChanged() {
    do { try load() } catch { configError = error.localizedDescription }
    guard var next = state else { return }
    next.refresh(desk.addons)
    show(next)
  }

  private func voiceStatus(of figure: String) -> Message? {
    guard var message = cast?.voice(of: figure)?.message else { return nil }
    let outlook = voices.outlook(of: figure)
    message["figure"] = figure
    message["hasKey"] = outlook.hasKey
    message["error"] = outlook.failure
    return message
  }

  private func status(_ state: StageState) throws -> Message {
    var message = activity()
    if let issues = director?.playbackProblems, !issues.isEmpty { message["problems"] = issues }
    message["scene"] = try state.message()
    message["overlaps"] = state.overlaps.isEmpty ? nil : state.overlaps
    message["lights"] = settings.lights.names
    message["voice"] = voiceStatus(of: state.figure.addon)
    message["film"] = films.status
    message["take"] = takes.status
    message["console"] = isConsoleOpen
    message["watch"] = watch?.status
    message["watches"] = settings.watches.isEmpty ? nil : settings.watches.map(\.name)
    message["configError"] = configError
    message["pendingAddons"] = desk.pending.isEmpty ? nil : desk.pending
    return message
  }
}
