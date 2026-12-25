import Foundation
import HyprAvatarControl
import HyprIPC

/// Everything on the stage that slides can change and that stays afterwards.
struct StageSetting: Codable, Equatable, Sendable {
  fileprivate let room: Room
  fileprivate let light: String?
  fileprivate(set) var photo: Photo?
  fileprivate let camera: CameraShot
  let figure: StageSource
  fileprivate let place: StageSource
  fileprivate var props: [Prop]
  fileprivate let design: StageDesign?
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
        props: props, design: design, avatar: avatar)
    }
    set {
      (room, light, photo, camera) = (
        newValue.room, newValue.light, newValue.photo, newValue.camera
      )
      (figure, place, props) = (newValue.figure, newValue.place, newValue.props)
      design = newValue.design
      let gesture = avatar.gesture
      avatar = newValue.avatar
      avatar.gesture = gesture
    }
  }

  /// Resolve chance only once, even when the opening of a talk gets the same command.
  mutating func keep(
    _ args: [String], lights: LightTable, addons: [String: Addon], now: Date = .now,
    choosing pick: (ClosedRange<Int>) -> Int = { Int.random(in: $0) }
  ) throws -> Message {
    if args.first == AvatarCommand.callProp.rawValue, args.count == 4,
      let index = props.firstIndex(where: { $0.id == args[1] }),
      let addon = addons[props[index].addon],
      let spin = try props[index].resolveSpin(args, of: addon, at: now, choosing: pick)
    {
      try apply(spin.command, lights: lights, addons: addons, now: now)
      if let saved = opening?.props.firstIndex(where: { $0.id == args[1] }) {
        opening?.props[saved].keepSpin(from: props[index])
      }
      return spin.reply
    }
    try keep { try $0.apply(args, lights: lights, addons: addons, now: now) }
    return ["accepted": true]
  }

  /// Change the stage for longer than the current talk, which otherwise undoes the change at its end.
  mutating func keep(_ change: (inout StageState) throws -> Void) rethrows {
    try change(&self)
    guard let opening else { return }
    var before = self
    before.setting = opening
    before.show(nil)
    if (try? change(&before)) != nil { self.opening = before.setting }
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

  /// The stage on which the talk of a film begins, without anything that an open talk has done.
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
    restore(opening, addons)
    for command in deck?.slides.flatMap({ $0.commands ?? [] }) ?? []
    where command[0] == AvatarCommand.setNotice.rawValue {
      if let id = try? NoticePatch(command[1]).id { _ = dismiss(id) }
    }
  }

  private mutating func restore(_ opening: StageSetting, _ addons: [String: Addon]) {
    let visible = props
    let last = figure
    setting = opening
    if figure.addon == last.addon { figure.calls?.settle(after: last.calls ?? [:]) }
    refresh(addons)
    settleProps(after: visible, addons: addons)
  }

  /// Skipped spins determine the next field, but only a new spin on the visible slide plays.
  mutating func settleProps(
    after visible: [Prop], addons: [String: Addon], exceptAt now: Date? = nil
  ) {
    for index in props.indices {
      let prop = props[index]
      guard let addon = addons[prop.addon] else { continue }
      props[index].settle(after: visible.first { $0.id == prop.id }, of: addon, exceptAt: now)
    }
  }

  /// Bring the stage to where the slides before this one leave it, unless it follows the current one. A way
  /// back begins with the stage of the opening. A skipped command can predate a still visible spin.
  mutating func prepare(
    _ deck: Deck, after last: Int, starts: [Date], lights: LightTable, addons: [String: Addon]
  ) -> [String] {
    let next = deck.index
    guard next != last + 1, let opening, deck.slides.contains(where: { $0.commands != nil })
    else { return [] }
    let isBack = next <= last
    if isBack { restore(opening, addons) }
    let first = isBack ? 0 : last + 1
    replayProps(from: starts[first], until: starts[next])
    return (first..<next).flatMap { index in
      let commands = (deck.slides[index].commands ?? []).filter(Self.lasts)
      return direct(commands, on: index, lights: lights, addons: addons, now: starts[index])
    }
  }

  /// Gestures, effects and notices belong only to the moment in which their slide appears.
  private static func lasts(_ command: [String]) -> Bool {
    let passing: [AvatarCommand] = [.gesture, .effect, .setNotice, .removeNotice]
    return !passing.contains { $0.rawValue == command[0] }
  }
}
