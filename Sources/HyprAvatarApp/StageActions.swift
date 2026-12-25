import HyprAvatarControl
import HyprConfig

/// What the user can do right now. The menu and the director's console offer the same actions.
struct StageActions {
  let state: StageState
  let settings: AvatarSettings
  let addons: [AddonManifest]
  let voice: Voice?
  let ownVoiceList: [OwnVoice]
  let elevenVoiceList: [OwnVoice]
  let isExporting: Bool
  let isConsoleOpen: Bool

  var text: AppText { AppText(settings.language) }
}

extension StageActions {
  var showStage: StageAction { StageAction(text("Show Stage"), .activate) }
  var console: StageAction {
    StageAction(text("Director’s Console"), .console, "toggle", isOn: isConsoleOpen)
  }
  var resetScene: StageAction { StageAction(text("Reset Scene"), .resetScene) }
  var installAddon: StageAction {
    StageAction(text("Install Add-on…"), .installAddon, panel: .addon)
  }
  var askForVoiceKey: StageAction {
    StageAction(
      text("Key for the Voice…"), .askForVoiceKey, isEnabled: voice?.model != .sound)
  }
  var connectElevenLabs: StageAction {
    StageAction(text("Key for ElevenLabs…"), .connectVoices, VoiceService.elevenLabs.rawValue)
  }
  var reload: StageAction { StageAction(text("Reload Configuration"), .reload) }
  var quit: StageAction { StageAction(text("Quit HyprAvatar"), .quit) }
}

/// The stage and what stands on it.
extension StageActions {
  /// Own lights keep the name from the configuration.
  var lights: [StageAction] {
    settings.lights.names.map { name in
      StageAction(
        LightTable.builtIn.contains(name) ? text(name.capitalized) : name, .light, name,
        isOn: state.light == name)
    }
  }

  var cameras: [StageAction] {
    CameraShot.allCases.map {
      StageAction(text($0.title), .camera, $0.rawValue, isOn: state.camera == $0)
    }
  }

  var rooms: [StageAction] {
    [use(text("Empty Stage"), "construct", instead: state.place.addon)]
      + installed(.room, instead: state.place.addon)
  }

  var effects: [StageAction] {
    Effect.allCases.map { StageAction(text($0.rawValue.capitalized), .effect, $0.rawValue) }
  }

  /// Every prop, or each of its copies on the stage to take it off again.
  var props: [StageAction] {
    addons.filter { $0.kind == .prop }.flatMap { addon in
      let copies = state.props.filter { $0.addon == addon.id }
      guard !copies.isEmpty else {
        return [StageAction(addon.title(for: addon.id, text), .setProp, #"{"id":"\#(addon.id)"}"#)]
      }
      return copies.map {
        StageAction(addon.title(for: $0.id, text), .removeProp, $0.id, isOn: true)
      }
    }
  }

  /// The projects of the configuration. Choosing the watched one again ends it.
  var watches: [StageAction] {
    settings.watches.map(\.name).map {
      let isOn = state.watch?.project == $0
      return StageAction($0, .watch, isOn ? WatchPlan.off : $0, isOn: isOn)
    }
  }

  var recap: StageAction {
    StageAction(text("What Has Happened Since Yesterday"), .recap, isEnabled: state.watch != nil)
  }

  var setPhoto: StageAction {
    StageAction(text("Photo as Backdrop…"), .setPhoto, panel: .medium)
  }

  var removePhoto: StageAction {
    StageAction(text("Remove Photo"), .removePhoto, isEnabled: state.photo != nil)
  }
}

/// The figure and its voice.
extension StageActions {
  var figures: [StageAction] {
    [use("Axo", "axo", instead: state.figure.addon)]
      + installed(.avatar, instead: state.figure.addon)
  }

  var importTake: StageAction {
    StageAction(text("Recording as Figure…"), .importTake, panel: .recording)
  }

  /// The own moods of the figure and the shared ones that suit it.
  var moods: [StageAction] {
    own("mood")
      + (figure?.moods ?? Mood.allCases).map {
        StageAction(
          text($0.rawValue.capitalized), .mood, $0.rawValue,
          isOn: (state.avatar.mood ?? .neutral) == $0)
      }
  }

  /// The own gestures of the figure and the shared ones that suit it. An own one replaces a shared one of the same name.
  var gestures: [StageAction] {
    let own = own("gesture").map { StageAction($0.title, calling: $0.args) }
    let shared = (figure?.gestures ?? Gesture.allCases).map {
      StageAction(text($0.rawValue.capitalized), .gesture, $0.rawValue)
    }
    return own + shared.filter { action in !own.contains { $0.title == action.title } }
  }

  var directions: [StageAction] {
    [("To the Left", "-60"), ("To the Audience", "0"), ("To the Right", "60")].map {
      StageAction(text($0), .turn, $1, isOn: Double($1) == state.avatar.yaw)
    }
  }

  var silence: StageAction {
    StageAction(text("Stop Speaking"), .silence, isEnabled: state.speech != nil)
  }

  var microphone: StageAction {
    StageAction(
      text("Lips Follow the Microphone"), .microphone, "toggle", isOn: state.microphone == true)
  }

  var mirror: StageAction {
    StageAction(text("Mirror Me"), .mirror, "toggle", isOn: state.mirror == true)
  }
}

/// The talk, the display and what they look like.
extension StageActions {
  var openTalk: StageAction {
    StageAction(text("Open Presentation…"), .openDeck, panel: .talk)
  }

  /// Every slide with its number, to jump there.
  var slides: [StageAction] {
    (state.deck?.slides ?? []).enumerated().map { index, slide in
      let number = String(index + 1)
      return StageAction(
        [number, slide.title].compactMap(\.self).joined(separator: " · "), .goDeck, number,
        isOn: state.deck?.index == index)
    }
  }

  var playback: StageAction {
    let isPlaying = state.deck?.isPlaying == true
    return go(isPlaying ? "Pause Presentation" : "Play Presentation", isPlaying ? "pause" : "play")
  }

  var next: StageAction { go("Next Slide", "next", isPossible: state.deck?.isAtEnd == false) }

  var previous: StageAction {
    go("Previous Slide", "previous", isPossible: state.deck?.isAtStart == false)
  }

  var endTalk: StageAction {
    StageAction(text("End Presentation"), .closeDeck, isEnabled: state.deck != nil)
  }

  var showSlide: StageAction { StageAction(text("Show Slide…"), .setDisplay, panel: .medium) }

  var closeDisplay: StageAction {
    StageAction(text("Close Display"), .removeDisplay, isEnabled: state.display != nil)
  }

  var designs: [StageAction] {
    let current = state.design?.addon ?? StageDesign.usual
    return [use(text("Hologram"), StageDesign.usual, instead: current)]
      + installed(.design, instead: current)
  }

  var exportFilm: StageAction { export("Export as Film…", .film) }
  var exportSlides: StageAction { export("Export Slides as PDF…", .slides) }

  var cancelExport: StageAction {
    StageAction(text("Cancel Export"), .cancelFilm, isEnabled: isExporting)
  }

  private func go(_ title: String, _ target: String, isPossible: Bool = true) -> StageAction {
    StageAction(text(title), .goDeck, target, isEnabled: state.deck != nil && isPossible)
  }

  private func export(_ title: String, _ panel: FilePanel) -> StageAction {
    StageAction(
      text(title), .exportFilm, panel: panel, isEnabled: state.deck != nil && !isExporting)
  }
}

extension StageActions {
  private func use(_ title: String, _ id: String, instead current: String) -> StageAction {
    StageAction(title, .use, id, isOn: id == current)
  }

  private func installed(_ kind: AddonManifest.Kind, instead current: String) -> [StageAction] {
    addons.filter { $0.kind == kind }.map { use($0.name, $0.id, instead: current) }
  }
}

extension Deck.Slide {
  /// A picture, a page of a document or a slide without a display has none.
  fileprivate var title: String? { display?.card?.title }
}

extension CameraShot {
  fileprivate var title: String {
    switch self {
    case .auto: "Figure and Props"
    case .full: "Full Figure"
    case .half: "Upper Body"
    case .close: "Face"
    case .wide: "Whole Room"
    case .side: "From the Side"
    }
  }
}
