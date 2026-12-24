import AppKit

extension Desktop {
  func workspaceRuleStatus(_ rules: [String: WorkspaceRule], snapshot: DisplaySnapshot?)
    -> [String: Object]
  {
    var status: [String: Object] = [:]
    for (name, rule) in rules {
      let display = spaces[name]?.location?.screen.display
      var row: Object = [
        "monitor": rule.monitor, "initialLayout": rule.layout.rawValue, "pending": true,
      ]
      row["display"] = display
      if let apps = rule.apps {
        row["apps"] = apps.rows.map(\.apps)
        row["weights"] = apps.rows.map(\.weight)
      }
      if let snapshot {
        let target = rule.resolve(in: snapshot.areas, primary: snapshot.primary)
        row["targetDisplay"] = target.display
        row["fallback"] = target.fallback
        row["pending"] = display != target.display
      }
      status[name] = row
    }
    return status
  }

  func workspaceNavigationStatus(excluding: Set<String>) -> [String: String] {
    let targets = workspaceTargets(excluding: excluding)
    return ["next": targets[.next], "previous": targets[.previous], "last": targets[.last]]
      .compactMapValues { $0 }
  }
}

extension Host {
  func status() -> Object {
    let refused = targets.keys.sorted().first { id in
      guard let target = targets[id], let window = native[id], jobs[id] == nil else { return false }
      return !window.frame.matches(target)
    }
    let windows: [Object] = native.values.sorted { $0.id < $1.id }.map { window in
      let id = window.id
      let owner = desktop.owner(of: id) ?? ""
      var info: Object = [
        "id": id, "app": window.bundle, "workspace": owner,
        "pid": window.pid, "number": window.number, "tiled": activeTiles.contains(id),
        "maximized": desktop.spaces[owner]?.maximizedWindow == id,
        "floating": desktop.spaces[owner]?.floating[id] != nil,
        "frame": window.frame.coordinates, "minimized": window.minimized,
        "hidden": desktop.hidden.contains(id),
        "atTarget": targets[id].map { window.frame.matches($0) } ?? false,
      ]
      if !suspended.contains(id) {
        info["nativeSpace"] = desktop.spaces[owner]?.location?.screen.uuid
      }
      info["onActiveSpace"] = !suspended.contains(id) && desktop.isAvailable(owner)
      info["previewFrame"] = streams.previews.frame(id)?.coordinates
      return info
    }
    return [
      "enabled": enabled, "trusted": AXIsProcessTrusted(), "windows": windows,
      "active": desktop.name, "focused": desktop.current.focus ?? "",
      "primaryDisplay": recovery.confirmed?.primary ?? "",
      "workspaceRules": desktop.workspaceRuleStatus(
        settings.workspaceRules, snapshot: enabled && !updatingDisplays ? recovery.confirmed : nil),
      "workspaceNavigation": enabled && !updatingDisplays
        ? desktop.workspaceNavigationStatus(excluding: excluded) : [:],
      "displays": desktop.visible.filter { desktop.areas[$0.key] != nil },
      "login": LoginItem.status, "resumeTiling": resumeTiling, "recovery": watchdog.status,
      "drag": feedback.status, "dragPreview": settings.dragPreview,
      "nativeSpaces": spaceStatus(), "updatingDisplays": updatingDisplays,
      "layout": desktop.current.layout.rawValue,
      "desktopEdge": desktop.desktopEdge?.width ?? 0,
      "gap": settings.gap, "configError": diagnostics.configError,
      "stream": streams.status(apps: settings.capturedApps),
      "liveResizeApps": settings.liveResizeApps.sorted(),
      "error": diagnostics.failure ?? refused.map { "Window refused target: " + $0 } ?? "",
    ]
  }
}
