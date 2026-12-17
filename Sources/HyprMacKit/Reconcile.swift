import AppKit

extension Host {
  func apply(animation override: Animation? = nil) {
    guard enabled, !updatingDisplays else { return }
    if mouseDown { return events.changed() }
    updateIcon()
    defer { scheduleSave() }
    let excluded = Set(native.values.filter(\.minimized).map(\.id)).subtracting(owned)
    let frames = desktop.frames(
      gap: settings.gap, excluding: excluded.union(suspended), minimums: minimums)
    let animation = override ?? settings.animation
    let previews = streams.prepare(
      native.filter { id, window in
        frames[id] != nil && !pending.contains(id) && !window.minimized
          && settings.streams(id, bundle: window.bundle, in: desktop)
      }, changes: frames.filter { targets[$0.key] != $0.value }, animation: animation)
    for (id, window) in native {
      if desktop.hidden.contains(id) {
        interruptMotion(id)
        targets[id] = nil
        continue
      }
      guard !pending.contains(id), !suspended.contains(id) else { continue }
      guard let workspace = desktop.owner(of: id) else { continue }
      let action = desktop.visibility(
        of: workspace, minimized: window.minimized, owned: owned.contains(id))
      if action != .leave {
        jobs[id]?.cancel()
        jobs[id] = nil
        targets[id] = nil
        let hide = action == .minimize
        guard window.setMinimized(hide) else {
          failure = "Window refused visibility change: " + id
          continue
        }
        if hide { owned.insert(id) }
        pending.insert(id)
        Task {
          let confirmed = await window.awaitVisibility(minimized: hide)
          pending.remove(id)
          guard native[id] != nil else { return }
          guard confirmed else {
            failure = "Visibility not confirmed: " + id
            if hide { owned.remove(id) }
            if enabled
              && hide == desktop.areas.keys.contains(where: { desktop.visible[$0] == workspace })
            {
              refresh()
            }
            return
          }
          native[id]?.minimized = hide
          if !hide {
            owned.remove(id)
            if enabled && desktop.current.focus == id && !desktop.hidden.contains(id) {
              window.raise()
            }
          }
          if enabled { apply() } else { restore() }
        }
        continue
      }
      guard let target = frames[id] else {
        jobs[id]?.cancel()
        jobs[id] = nil
        targets[id] = nil
        continue
      }
      if targets[id] == target { continue }
      targets[id] = target
      let previous = jobs[id]
      previous?.cancel()
      let prepared = previews[id]
      jobs[id] = Task {
        await previous?.value
        guard !Task.isCancelled else { return }
        let preview = await streams.previews.ready(id, prepared)
        guard !Task.isCancelled else { return }
        let placement = preview == nil ? animation : .correction
        let worker = Task.detached { await window.move(to: target, animation: placement) }
        let result = await withTaskCancellationHandler {
          await worker.value
        } onCancel: {
          worker.cancel()
        }
        guard !Task.isCancelled else { return }
        if let preview { streams.previews.finish(id, preview: preview, actual: result?.frame) }
        jobs[id] = nil
        if let actual = result?.frame { native[id]?.frame = actual }
        if let size = result?.newMinimum(after: minimums[id] ?? .zero),
          desktop.spaces[workspace]?.order.contains(id) == true
        {
          minimums[id] = size
          apply(animation: .correction)
        }
      }
    }
  }

  func restore() {
    defer { scheduleSave() }
    events.drag = nil
    events.press(nil)
    streams.stop()
    for job in jobs.values { job.cancel() }
    jobs = [:]
    targets = [:]
    minimums = [:]
    for id in owned where native[id]?.setMinimized(false) == true {
      owned.remove(id)
      native[id]?.minimized = false
    }
  }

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
      "active": desktop.name, "displays": desktop.visible.filter { desktop.areas[$0.key] != nil },
      "login": LoginItem.status, "resumeTiling": resumeTiling, "recovery": watchdog.status,
      "nativeSpaces": spaceStatus(), "updatingDisplays": updatingDisplays,
      "layout": desktop.current.layout.rawValue,
      "desktopEdge": desktop.desktopEdge?.width ?? 0,
      "gap": settings.gap, "configError": configError,
      "stream": streams.status(apps: settings.capturedApps),
      "liveResizeApps": settings.liveResizeApps.sorted(),
      "error": failure ?? refused.map { "Window refused target: " + $0 } ?? "",
    ]
  }
}
