import HyprConfig

extension LauncherEntry {
  private static let show = ["launcher.show"]

  /// Join Lua actions, menu entries and the remaining Lua shortcuts without repeating a command.
  static func commands(menu: [MenuActions], settings: Settings, focus: String?) -> [LauncherEntry] {
    var shortcuts: [[String]: String] = [:]
    for (key, command) in settings.bindings.sorted(by: { $0.key < $1.key })
    where command != show && shortcuts[command] == nil {
      shortcuts[command] = Shortcut.label(key)
    }
    var entries = settings.actions.map { action in
      LauncherEntry(kind: .action, title: action.name, steps: [[NamedAction.run, action.name]])
    }
    entries += menu.filter { $0.args != show }.map { item in
      LauncherEntry(
        kind: item.args[0] == "workspace.focus" ? .workspace : .command, title: item.title,
        steps: [item.args.map { $0 == focus ? "focused" : $0 }])
    }
    let known = Set(entries.flatMap(\.steps))
    entries += shortcuts.keys.filter { !known.contains($0) }
      .sorted { $0.lexicographicallyPrecedes($1) }
      .map { command in
        LauncherEntry(
          kind: .shortcut, title: command.joined(separator: " "),
          subtitle: (try? Command.parse(command))?.description ?? "", steps: [command])
      }
    return entries.map { entry in
      var entry = entry
      entry.detail = shortcuts[entry.steps[0]] ?? ""
      return entry
    }
  }
}
