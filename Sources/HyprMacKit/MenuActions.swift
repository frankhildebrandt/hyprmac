struct MenuActions {
  let title: String
  let args: [String]
  static func entries(
    desktop: Desktop, enabled: Bool, trusted: Bool, needsScreenAccess: Bool = false,
    loginEnabled: Bool = false, excluding: Set<String> = []
  ) -> [MenuActions] {
    var items: [MenuActions] = []
    if !trusted {
      items.append(MenuActions(title: "Bedienungshilfen öffnen …", args: ["app.permissions"]))
    }
    if needsScreenAccess {
      items.append(
        MenuActions(title: "Bildschirmaufnahme öffnen …", args: ["app.screen_permissions"]))
    }
    items.append(
      MenuActions(
        title: enabled ? "Tiling pausieren" : "Tiling starten",
        args: ["desktop.enable", String(!enabled)]))
    if enabled {
      for layout in [Layout.dwindle, .master] {
        items.append(
          MenuActions(title: layout.rawValue.capitalized, args: ["layout.set", layout.rawValue]))
      }
      if let id = desktop.current.focus {
        items.append(
          MenuActions(
            title: desktop.current.maximized ? "Aufteilung wiederherstellen" : "Fenster maximieren",
            args: ["window.maximize", id, "toggle"]))
        let floating = desktop.current.floating[id] != nil
        items.append(
          MenuActions(
            title: floating ? "Fenster kacheln" : "Fenster frei bewegen",
            args: ["window.set_floating", id, String(!floating)]))
      }
      let targets = desktop.workspaceTargets(excluding: excluding)
      for (step, label) in [
        (WorkspaceStep.next, "Weiter"), (.previous, "Zurück"), (.last, "Zuletzt"),
      ] {
        if let name = targets[step] {
          items.append(MenuActions(title: label + " · " + name, args: [step.rawValue]))
        }
      }
      let names = Set(desktop.spaces.keys).union(["1", "2", "3", "4"])
      for name in names.sorted(by: Workspace.namePrecedes) where desktop.isAvailable(name) {
        items.append(MenuActions(title: "Workspace " + name, args: ["workspace.focus", name]))
      }
      items.append(MenuActions(title: "Fenster neu erfassen", args: ["desktop.refresh"]))
    }
    items.append(MenuActions(title: "Konfiguration neu laden", args: ["config.reload"]))
    items.append(
      MenuActions(title: "Bei Anmeldung öffnen", args: ["app.login", String(!loginEnabled)]))
    items.append(MenuActions(title: "HyprMac beenden", args: ["app.quit"]))
    return items
  }
}
