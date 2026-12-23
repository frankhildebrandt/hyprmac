import HyprAvatarControl

/// Everything on the stage that slides can change and that stays afterwards.
struct StageSetting: Codable, Equatable, Sendable {
  /// The opening the film will replay, even after live navigation.
  var projection: Display.Projection?
  fileprivate let room: Room
  fileprivate let light: String?
  fileprivate(set) var photo: Photo?
  fileprivate let camera: CameraShot
  fileprivate let figure: StageSource
  fileprivate let place: StageSource
  fileprivate let props: [Prop]
  fileprivate let avatar: StageState.Presenter

  /// After a restart its photo can be gone.
  mutating func dropPhoto(unless isThere: (String) -> Bool) {
    if let source = photo?.source, !isThere(source) { photo = nil }
  }
}

extension StageState {
  private var setting: StageSetting {
    get {
      StageSetting(
        room: room, light: light, photo: photo, camera: camera, figure: figure, place: place,
        props: props, avatar: avatar)
    }
    set {
      (room, light, photo, camera) = (
        newValue.room, newValue.light, newValue.photo, newValue.camera
      )
      (figure, place, props) = (newValue.figure, newValue.place, newValue.props)
      let gesture = avatar.gesture
      avatar = newValue.avatar
      avatar.gesture = gesture
    }
  }

  /// Change the stage for longer than the current talk, which otherwise undoes the change at its end.
  mutating func keep(_ change: (inout StageState) throws -> Void) rethrows {
    try change(&self)
    guard let opening else { return }
    var before = self
    before.setting = opening
    before.show(nil)
    if (try? change(&before)) != nil {
      self.opening = before.setting
      self.opening?.projection = opening.projection
    }
  }

  /// Remember the stage at the beginning of a talk. It ends the last one.
  mutating func open(_ addons: [String: Addon]) {
    tidy(addons)
    opening = setting
  }

  /// End the talk and leave the stage as it was before.
  mutating func close(_ addons: [String: Addon]) {
    tidy(addons)
    (deck, opening, speech) = (nil, nil, nil)
    show(nil)
  }

  /// The empty stage on which the talk of a film begins, without anything that an open talk has done.
  func beforeTalk(_ lights: LightTable, _ addons: [String: Addon]) -> StageState {
    var stage = self
    stage.close(addons)
    stage.restore(lights, addons)
    stage.projections = nil
    return stage
  }

  /// Undo what the slides did on the stage. Everything else stays.
  private mutating func tidy(_ addons: [String: Addon]) {
    guard let opening else { return }
    setting = opening
    refresh(addons)
    for command in deck?.slides.flatMap({ $0.commands ?? [] }) ?? []
    where command[0] == AvatarCommand.setNotice.rawValue {
      if let id = try? NoticePatch(command[1]).id { _ = dismiss(id) }
    }
  }

  /// Bring the stage to where the slides before this one leave it, unless it follows the current one. A way
  /// back begins with the stage of the opening.
  mutating func prepare(
    _ deck: Deck, after last: Int, lights: LightTable, addons: [String: Addon]
  ) {
    let next = deck.index
    guard next != last + 1, let opening, deck.slides.contains(where: { $0.commands != nil })
    else { return }
    let isBack = next <= last
    if isBack {
      setting = opening
      refresh(addons)
    }
    for slide in deck.slides[(isBack ? 0 : last + 1)..<next] {
      _ = direct((slide.commands ?? []).filter(Self.lasts), lights: lights, addons: addons)
    }
  }

  /// Gestures, effects and notices belong only to the moment in which their slide appears.
  private static func lasts(_ command: [String]) -> Bool {
    let passing: [AvatarCommand] = [.gesture, .effect, .setNotice, .removeNotice]
    return !passing.contains { $0.rawValue == command[0] }
  }
}
