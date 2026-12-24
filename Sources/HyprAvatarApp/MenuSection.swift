import HyprAvatarControl

/// One menu in the menu bar. The menus follow the things on the stage.
struct MenuSection: Equatable {
  enum Entry: Equatable {
    case action(StageAction)
    case choice(String, [StageAction])
    case separator
  }

  let title: String
  let entries: [Entry]

  static func all(_ stage: StageActions) -> [MenuSection] {
    [app(stage), scene(stage), figure(stage), voice(stage), talk(stage)]
  }

  /// Every action, also those of the submenus.
  var actions: [StageAction] {
    entries.flatMap { entry -> [StageAction] in
      switch entry {
      case .action(let action): [action]
      case .choice(_, let actions): actions
      case .separator: []
      }
    }
  }

  var titles: [String] {
    let choices = entries.compactMap { if case .choice(let title, _) = $0 { title } else { nil } }
    return [title] + choices + actions.map(\.title)
  }

  private static func app(_ stage: StageActions) -> MenuSection {
    MenuSection(
      title: "HyprAvatar",
      entries: [
        .action(stage.installAddon), .action(stage.reload), .separator, .action(stage.quit),
      ])
  }

  private static func scene(_ stage: StageActions) -> MenuSection {
    let text = stage.text
    return MenuSection(
      title: text("Stage"),
      entries: [
        .action(stage.showStage), .action(stage.console), .separator,
        .choice(text("Light"), stage.lights),
        .choice(text("Camera"), stage.cameras), .choice(text("Effects"), stage.effects), .separator,
        .choice(text("Room"), stage.rooms),
      ] + specials(stage, .room) + [.choice(text("Props"), stage.props)] + specials(stage, .prop)
        + (stage.watches.isEmpty
          ? []
          : [.separator, .choice(text("Watch a Project"), stage.watches), .action(stage.recap)])
        + [
          .separator,
          .action(stage.setPhoto), .action(stage.removePhoto), .separator,
          .action(stage.resetScene),
        ])
  }

  private static func figure(_ stage: StageActions) -> MenuSection {
    let text = stage.text
    return MenuSection(
      title: text("Figure"),
      entries: [
        .choice(text("Appearance"), stage.figures), .choice(text("Mood"), stage.moods),
        .choice(text("Gestures"), stage.gestures),
        .choice(text("Direction"), stage.directions),
      ] + specials(stage, .avatar) + [
        .separator, .action(stage.microphone), .action(stage.silence),
      ])
  }

  /// Everything that the add-ons on the stage bring along, with the name of the figure, the room or the prop.
  private static func specials(_ stage: StageActions, _ kind: AddonManifest.Kind) -> [Entry] {
    stage.specials.filter { $0.kind == kind }.flatMap { special in
      special.groups.map { group in
        .choice(
          [special.owner, group.title].compactMap(\.self).joined(separator: ": "), group.actions)
      }
    }
  }

  private static func voice(_ stage: StageActions) -> MenuSection {
    let text = stage.text
    return MenuSection(
      title: text("Voice"),
      entries: [
        .choice(text("Model"), stage.voiceModels), .choice(text("Language"), stage.languages),
        .choice(text("Female"), stage.speakers(female: true)),
        .choice(text("Male"), stage.speakers(female: false)), .separator,
        .action(stage.askForVoiceKey),
      ])
  }

  private static func talk(_ stage: StageActions) -> MenuSection {
    MenuSection(
      title: stage.text("Presentation"),
      entries: [
        .action(stage.openTalk), .action(stage.next), .action(stage.previous),
        .action(stage.playback), .action(stage.endTalk), .separator, .action(stage.showSlide),
        .action(stage.closeDisplay), .choice(stage.text("Design"), stage.designs), .separator,
        .action(stage.exportFilm), .action(stage.exportSlides), .action(stage.cancelExport),
      ])
  }
}
