import Foundation
import HyprAvatarControl
import HyprIPC

/// Everything the stage shows. The page always receives the whole state and only draws it.
struct StageState: Codable, Equatable, Sendable {
  /// Something that plays once.
  struct Cue<Name: Codable & Equatable & Sendable>: Codable, Equatable, Sendable {
    let name: Name
    /// A new number plays the same one again.
    let serial: Int

    init(_ name: Name, after last: Self?) {
      (self.name, serial) = (name, (last?.serial ?? 0) + 1)
    }
  }

  struct Presenter: Codable, Equatable, Sendable {
    var x = 0.0
    var z = 0.0
    var yaw = 0.0
    var gesture: Cue<Gesture>?
    /// Missing in the usual mood.
    var mood: Mood?
  }

  var room: Room
  /// Stays when the light changes. Only choosing the empty holodeck removes it.
  var photo: Photo?
  private(set) var display: Display?
  var projections: ProjectionCycle?
  private(set) var timer: Countdown?
  var deck: Deck?
  /// The stage before the first slide, as long as a talk is open.
  var opening: StageSetting?
  /// The newest one is last.
  private(set) var notices: [Notice]?
  /// Counts every notice and every change, so that no two look the same.
  private var noticeSerial: Int?
  var avatar = Presenter()
  var figure = StageSource.axo
  var place = StageSource.construct
  var props: [Prop] = []
  /// Missing for the usual look.
  var design: StageDesign?
  private(set) var effect: Cue<Effect>?
  /// The number of the last hard cut. Missing before the first one.
  private(set) var cut: Int?
  var speech: Speech?
  /// Missing while the stage watches no project.
  var watch: StageWatch?
  /// The voices that were chosen for figures while the app was running. The others speak as in the configuration.
  var voices: [String: Voice]?
  /// An older scene has only one chosen voice.
  private(set) var voice: Voice?
  /// The figure follows the voice in the microphone. Missing while it is off.
  var microphone: Bool?
  /// The figure does what the person in front of the camera does. Missing while it is off.
  var mirror: Bool?
  var camera: CameraShot
  /// The named light, as long as no single scene change has altered it.
  var light: String?

  init(light: String, camera: CameraShot, lights: LightTable) throws {
    room = try lights.room(light)
    self.light = light
    self.camera = camera
  }

  /// Apply one validated command. An error leaves the state unchanged.
  mutating func apply(
    _ args: [String], lights: LightTable, addons: [String: Addon] = [:], now: Date? = nil,
    visible: [Prop] = []
  ) throws {
    let command = try AvatarCommand.validated(args)
    switch command {
    case .setScene:
      let patch = try ScenePatch(args[1])
      room = try patch.applied(to: room)
      light = nil
      if patch.clearsPhoto { photo = nil }
    case .light:
      room = try lights.room(args[1])
      light = args[1]
      if room.backdrop == Room.holodeck { photo = nil }
    case .gesture:
      if let gesture = Gesture(rawValue: args[1]) { play(gesture) }
    case .mood: avatar.mood = Mood(rawValue: args[1]).flatMap { $0 == .neutral ? nil : $0 }
    case .effect:
      if let effect = Effect(rawValue: args[1]) { play(effect) }
    case .move:
      guard let x = Double(args[1]), let z = Double(args[2]) else { return }
      try place.space?.check(x: x, z: z)
      (avatar.x, avatar.z) = (x, z)
    case .turn: avatar.yaw = Double(args[1]) ?? avatar.yaw
    case .camera: camera = CameraShot(rawValue: args[1]) ?? camera
    case .use: try use(args[1], addons)
    case .setProp: try set(PropPatch(args[1]), addons)
    case .removeProp: props.remove(at: try index(of: args[1]))
    case .callProp:
      let index = try index(of: args[1])
      guard let addon = addons[props[index].addon] else { return }
      let prior = visible.first { $0.id == args[1] && $0.addon == addon.manifest.id }
      try props[index].call(args[2], args[3], of: addon, at: now, after: prior)
    case .callAddon: try call(args[1], args[2], args[3], addons)
    case .setNotice: _ = try notify(NoticePatch(args[1]))
    case .removeNotice:
      guard dismiss(args[1]) else { throw CommandError("There is no notice " + args[1]) }
    case .status, .say, .silence, .microphone, .mirror, .console, .listVoices, .setVoice,
      .createVoice, .askForVoiceKey, .connectVoices,
      .resetScene,
      .setPhoto,
      .removePhoto,
      .setDisplay,
      .removeDisplay, .watch, .recap,
      .openDeck, .goDeck, .closeDeck, .exportFilm, .cancelFilm, .listProps,
      .listAddons, .installAddon, .importTake, .readTake,
      .removeAddon, .picture, .activate, .reload, .quit:
      break
    }
  }

  /// Put a slide on the display or close it. Its timer starts to run.
  mutating func show(
    _ slide: Display?, timer start: Countdown.Start = .goesOn, now: Date = .now
  ) {
    timer = Countdown(slide, after: timer, start: start, now: now)
    var cycle = projections ?? ProjectionCycle()
    display = cycle.show(slide, after: display, now: now)
    projections = cycle
    makeWay()
  }

  /// The change to this state is a hard cut.
  mutating func cutHere() { cut = (cut ?? 0) + 1 }

  mutating func play(_ gesture: Gesture) {
    avatar.gesture = Cue(gesture, after: avatar.gesture)
  }

  mutating func play(_ effect: Effect) { self.effect = Cue(effect, after: self.effect) }

  /// Show a notice and return it. A new one pushes out the oldest if there are too many, errors go last.
  mutating func notify(_ patch: NoticePatch) throws -> Notice {
    var list = notices ?? []
    let id = patch.id ?? "n\((1...).first { n in !list.contains { $0.id == "n\(n)" } } ?? 1)"
    let index = list.firstIndex { $0.id == id }
    let serial = (noticeSerial ?? 0) + 1
    let notice = try patch.applied(to: index.map { list[$0] }, id: id, serial: serial)
    noticeSerial = serial
    if let index { list[index] = notice } else { list.append(notice) }
    if list.count > Notice.limit {
      list.remove(at: list.dropLast().firstIndex { $0.kind != .error } ?? 0)
    }
    notices = list
    return notice
  }

  /// Take a notice away. The answer tells whether it was visible.
  mutating func dismiss(_ id: String) -> Bool {
    guard let list = notices, list.contains(where: { $0.id == id }) else { return false }
    notices = list.count == 1 ? nil : list.filter { $0.id != id }
    return true
  }

  /// Follow installed, updated and removed add-ons.
  mutating func refresh(_ addons: [String: Addon]) {
    figure = figure.updated(addons) ?? .axo
    place = place.updated(addons) ?? .construct
    props = props.compactMap { prop in addons[prop.addon].map(prop.updated) }
    design = design.flatMap { addons[$0.addon] }.flatMap(StageDesign.init)
    enter()
  }

  /// Bring a saved scene up to date with the lights and add-ons of today. The microphone and the camera wait until
  /// somebody turns them on again.
  mutating func restore(_ lights: LightTable, _ addons: [String: Addon]) {
    (notices, speech, microphone, mirror) = (nil, nil, nil, nil)
    if figure.addon == AddonManifest.live { figure = .axo }
    if let voice { (voices, self.voice) = ([figure.addon: voice], nil) }
    takeDownWall()
    if let name = light, let current = try? lights.room(name) { room = current }
    refresh(addons)
  }

  private mutating func use(_ id: String, _ addons: [String: Addon]) throws {
    if id == StageSource.axo.addon {
      figure = .axo
      return
    }
    if id == StageSource.construct.addon {
      place = .construct
      return
    }
    if id == StageDesign.usual {
      design = nil
      return
    }
    guard let addon = addons[id] else {
      throw CommandError("Unknown add-on " + id, reason: "Unknown add-on")
    }
    switch addon.manifest.kind {
    case .avatar where figure.addon == id: break
    case .avatar: figure = StageSource(addon)
    case .room:
      if place.addon != id { place = StageSource(addon) }
      enter()
      if let own = addon.manifest.light { (room, light) = (own, nil) }
    case .design: design = StageDesign(addon)
    case .prop:
      throw CommandError(
        "\(id) is a prop. Place it with avatar.prop.set.", reason: "Expected prop(id, { ... })")
    }
  }

  /// Bring the figure to the nearest free spot of a small room.
  private mutating func enter() {
    guard let space = place.space else { return }
    (avatar.x, avatar.z) = space.nearest(x: avatar.x, z: avatar.z)
  }

  /// The ID names the figure or the room, whichever is on the stage.
  private mutating func call(
    _ id: String, _ function: String, _ values: String, _ addons: [String: Addon]
  ) throws {
    guard let addon = addons[id] else { throw CommandError("\(id) has no functions") }
    switch id {
    case figure.addon: try figure.calls?.play(function, values, of: addon)
    case place.addon: try place.calls?.play(function, values, of: addon)
    default:
      let hint =
        addon.manifest.kind == .prop
        ? "is a prop. Call it with avatar.prop.call."
        : "is not on the stage. Show it with avatar.use."
      throw CommandError(id + " " + hint)
    }
  }

  private mutating func set(_ patch: PropPatch, _ addons: [String: Addon]) throws {
    if let index = props.firstIndex(where: { $0.id == patch.id }) {
      props[index] = try patch.applied(to: props[index])
      return
    }
    let name = patch.addon ?? patch.id
    guard let addon = addons[name], addon.manifest.kind == .prop else {
      throw CommandError("Unknown prop " + name, reason: "Unknown prop")
    }
    guard props.count < Prop.limit else {
      throw CommandError("The stage has room for \(Prop.limit) props")
    }
    props.append(try patch.applied(to: Prop(id: patch.id, addon: addon)))
    settle(props.count - 1)
  }

  private func index(of id: String) throws -> Int {
    guard let index = props.firstIndex(where: { $0.id == id }) else {
      throw CommandError("There is no prop \(id) on the stage. Place it with avatar.prop.set.")
    }
    return index
  }

  /// What the figures say aloud in the open talk.
  var words: [Passage] { deck?.words(goingOnWith: figure.addon) ?? [] }

  /// Everything that is visible, built-in or installed.
  var sources: [StageSource] {
    [figure, place] + props.map { StageSource(addon: $0.addon, source: $0.source) }
  }

  /// The pictures of the display and of the whole talk.
  var slides: Set<String> { Set((deck?.pictures ?? []) + (display?.pictures ?? [])) }

  /// The photo behind the scene and the one to which the talk returns.
  var photos: Set<String> { Set([photo?.source, opening?.photo?.source].compactMap(\.self)) }

  /// The page and a client only need the place in the talk, not all of its slides. A card brings its design.
  func message(now: Date = .now) throws -> Message {
    var message = try Wire.message(self)
    for key in ["opening", "voices", "projections", "watch"] { message[key] = nil }
    message["deck"] = deck?.summary
    message["timer"] = timer?.message(now)
    message["design"] = design?.addon
    if display?.card != nil, let design {
      message["display"] = try display?.message(in: design.look)
    }
    return message
  }
}
