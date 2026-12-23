import HyprAvatarControl

/// Everything on the stage that slides can change and that stays afterwards.
struct StageSetting: Codable, Equatable, Sendable {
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

  /// Remember the stage at the beginning of a talk whose slides change it.
  mutating func open(_ deck: Deck) {
    opening = deck.slides.contains { $0.commands != nil } ? setting : nil
  }

  /// Bring the stage to where the slides before this one leave it, unless it follows the current one. A way
  /// back begins with the stage of the opening.
  mutating func prepare(
    _ deck: Deck, after last: Int, lights: LightTable, addons: [String: Addon]
  ) {
    let next = deck.index
    guard next != last + 1, let opening else { return }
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
