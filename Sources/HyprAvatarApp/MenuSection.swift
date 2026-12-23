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
        .action(stage.showStage), .separator, .choice(text("Light"), stage.lights),
        .choice(text("Camera"), stage.cameras), .choice(text("Room"), stage.rooms),
        .choice(text("Props"), stage.props), .choice(text("Effects"), stage.effects), .separator,
        .action(stage.setPhoto), .action(stage.removePhoto), .separator, .action(stage.resetScene),
      ])
  }

  private static func figure(_ stage: StageActions) -> MenuSection {
    let text = stage.text
    return MenuSection(
      title: text("Figure"),
      entries: [
        .choice(text("Appearance"), stage.figures), .choice(text("Mood"), stage.moods),
        .choice(text("Gestures"), stage.gestures), .separator, .action(stage.microphone),
        .action(stage.silence),
      ])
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
