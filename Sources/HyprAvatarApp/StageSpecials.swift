import HyprAvatarControl

/// What one figure, room or prop on the stage can do beyond the shared actions.
struct StageSpecials: Identifiable {
  struct Group: Identifiable {
    /// Single buttons have none.
    let title: String?
    let actions: [StageAction]
    var id: String { title ?? "" }
  }

  let kind: AddonManifest.Kind
  /// The ID of the add-on, or of the prop.
  let id: String
  let owner: String
  let groups: [Group]
  /// Functions with more values than a button can hold.
  let forms: [StageFunction]
}

extension StageActions {
  /// The add-on of the figure. The built-in one has none.
  var figure: AddonManifest? { addons.first { $0.id == state.figure.addon } }

  /// The figure comes first, then the room and the props. Those without functions are missing.
  var specials: [StageSpecials] {
    let props = state.props.map { ($0.addon, $0.id, $0.calls, AvatarCommand.callProp) }
    let sources = [state.figure, state.place].map {
      ($0.addon, $0.addon, $0.calls ?? [:], AvatarCommand.callAddon)
    }
    return (sources + props).compactMap { addon, id, calls, command in
      guard let addon = addons.first(where: { $0.id == addon }), !addon.functions.isEmpty else {
        return nil
      }
      return specials(of: addon, id: id, calls, command)
    }
  }

  /// The buttons for a parameter of this name among the functions of the figure.
  func own(_ parameter: String) -> [StageAction] {
    guard let figure else { return [] }
    return StageFunction.all(
      of: figure, id: figure.id, state.figure.calls ?? [:], command: .callAddon
    )
    .filter { $0.choice?.name == parameter }.flatMap { $0.choices(text) ?? [] }
  }

  /// Gestures and moods of the figure already stand among the shared ones.
  private func specials(
    of addon: AddonManifest, id: String, _ calls: AddonCalls, _ command: AvatarCommand
  ) -> StageSpecials {
    let functions = StageFunction.all(of: addon, id: id, calls, command: command).filter {
      addon.kind != .avatar || !["gesture", "mood"].contains($0.choice?.name)
    }
    let buttons = functions.compactMap { $0.button(text) }
    let choices = functions.compactMap { function in
      function.choices(text).map {
        StageSpecials.Group(title: text(function.name.readable), actions: $0)
      }
    }
    return StageSpecials(
      kind: addon.kind, id: id, owner: addon.title(for: id, text),
      groups: (buttons.isEmpty ? [] : [StageSpecials.Group(title: nil, actions: buttons)])
        + choices,
      forms: functions.filter { $0.choice == nil && $0.button(text) == nil })
  }
}
