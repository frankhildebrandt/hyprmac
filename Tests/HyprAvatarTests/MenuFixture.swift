import HyprAvatarControl

@testable import HyprAvatarApp

extension MenuSection {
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
}
