import AppKit

extension Host {
  var excluded: Set<String> {
    Set(native.values.filter(\.minimized).map(\.id)).subtracting(owned).union(suspended)
  }

  func apply(animation override: Animation? = nil) {
    guard enabled, !updatingDisplays else { return }
    if mouseDown { return events.changed() }
    updateIcon()
    defer { scheduleSave() }
    let unavailable = excluded
    desktop.dismissMaximizedWindows(excluding: unavailable)
    let frames = desktop.frames(
      gap: settings.gap, excluding: unavailable, minimums: minimums)
    activeTiles = desktop.activeTiles(in: frames).filter {
      native[$0]?.minimized == false && !pending.contains($0)
    }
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
          diagnostics.failure = "Window refused visibility change: " + id
          continue
        }
        if hide { owned.insert(id) }
        pending.insert(id)
        Task {
          let confirmed = await window.awaitVisibility(minimized: hide)
          pending.remove(id)
          guard native[id] != nil else { return }
          guard confirmed else {
            diagnostics.failure = "Visibility not confirmed: " + id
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
        if testPID != nil, result?.frame?.matches(target) != true {
          NSLog(
            "Fixture placement %@ requested %@, observed %@", id,
            NSStringFromRect(target), result?.frame.map(NSStringFromRect) ?? "no AX frame")
        }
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
    activeTiles.removeAll()
    desktop.dismissMaximizedWindows(paused: true)
    defer { scheduleSave() }
    feedback.finish(in: self)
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
}
