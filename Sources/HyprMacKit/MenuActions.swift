import HyprConfig

struct MenuActions {
  let title: String
  let args: [String]
  static func entries(
    desktop: Desktop, enabled: Bool, trusted: Bool, needsScreenAccess: Bool = false,
    loginEnabled: Bool = false, excluding: Set<String> = [], text: AppText = AppText()
  ) -> [MenuActions] {
    var items: [MenuActions] = []
    if !trusted {
      items.append(
        MenuActions(title: text("Open Accessibility Settings…"), args: ["app.permissions"]))
    }
    if needsScreenAccess {
      items.append(
        MenuActions(
          title: text("Open Screen Recording Settings…"), args: ["app.screen_permissions"]))
    }
    items.append(MenuActions(title: text("Search…"), args: ["launcher.show"]))
    items.append(
      MenuActions(
        title: enabled ? text("Pause Tiling") : text("Start Tiling"),
        args: ["desktop.enable", String(!enabled)]))
    if enabled {
      for layout in [Layout.dwindle, .master] {
        items.append(
          MenuActions(title: layout.rawValue.capitalized, args: ["layout.set", layout.rawValue]))
      }
      if let id = desktop.current.focus {
        items.append(
          MenuActions(
            title: desktop.current.maximized ? text("Restore Layout") : text("Maximize Window"),
            args: ["window.maximize", id, "toggle"]))
        let floating = desktop.current.floating[id] != nil
        items.append(
          MenuActions(
            title: floating ? text("Tile Window") : text("Float Window"),
            args: ["window.set_floating", id, String(!floating)]))
      }
      let targets = desktop.workspaceTargets(excluding: excluding)
      for (step, label) in [
        (WorkspaceStep.next, text("Next")), (.previous, text("Previous")),
        (.last, text("Last Used")),
      ] {
        if let name = targets[step] {
          items.append(MenuActions(title: label + " · " + name, args: [step.rawValue]))
        }
      }
      let names = Set(desktop.spaces.keys).union(["1", "2", "3", "4"])
      for name in names.sorted(by: Workspace.namePrecedes) where desktop.isAvailable(name) {
        items.append(
          MenuActions(title: text("Workspace %@", name), args: ["workspace.focus", name]))
      }
      items.append(MenuActions(title: text("Rescan Windows"), args: ["desktop.refresh"]))
    }
    items.append(MenuActions(title: text("Reload Configuration"), args: ["config.reload"]))
    items.append(
      MenuActions(title: text("Open at Login"), args: ["app.login", String(!loginEnabled)]))
    items.append(MenuActions(title: text("Quit HyprMac"), args: ["app.quit"]))
    return items
  }
}
