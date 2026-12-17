import AppKit

@MainActor final class DragFeedback {
  private let outlines = TileOutlines()
  private var sampling: Task<Void, Never>?
  private var touched = Set<String>()
  private var live: [String: CGRect] = [:]
  private(set) var projection: DragProjection?
  private(set) var grabbed: String?
  private(set) var busy = false
  var pointer: CGPoint?

  var status: Object {
    [
      "panels": outlines.visibleCount,
      "id": grabbed ?? "", "kind": projection?.kind.rawValue ?? "",
      "frames": projection?.changes.mapValues(\.coordinates) ?? [:],
      "live": live.mapValues(\.coordinates),
    ]
  }

  /// Follow the grabbed window. Await writes before requesting another frame.
  func start(_ drag: WindowDrag, host: Host) {
    guard let window = host.native[drag.id], host.targets[drag.id] != nil else { return }
    stop()
    host.interruptMotion(drag.id)
    grabbed = drag.id
    let previous = sampling
    sampling = Task {
      await previous?.value
      guard !Task.isCancelled else { return }
      busy = true
      defer { busy = false }
      var last: CGRect?
      var lastPointer: CGPoint?
      var shown: DragProjection?
      while !Task.isCancelled, host.enabled, host.mouseDown {
        let point = host.testPID == nil ? (CGEvent(source: nil)?.location ?? pointer) : pointer
        if let frame = await window.dragFrame(), frame != last || point != lastPointer {
          guard !Task.isCancelled else { return }
          last = frame
          lastPointer = point
          projection = host.desktop.projection(
            of: drag, frame: frame, at: point, targets: host.targets,
            gap: host.settings.gap, excluding: host.excluded, minimums: host.minimums)
          await resizeNeighbors(host)
        }
        guard !Task.isCancelled else { return }
        let show = host.settings.dragPreview ? projection : nil
        if shown != show {
          outlines.show(show, grabbed: drag.id)
          shown = show
        }
        do { try await Task.sleep(for: .milliseconds(16)) } catch { return }
      }
      if !Task.isCancelled {
        if let point = CGEvent(source: nil)?.location ?? lastPointer {
          host.events.release(at: point)
        }
        stop()
        host.events.changed()
      }
    }
  }

  func stop() {
    outlines.hide()
    sampling?.cancel()
    grabbed = nil
    pointer = nil
    projection = nil
  }

  func movedDirectly(_ id: String) -> Bool { touched.contains(id) }

  func finish(in host: Host) {
    stop()
    for id in touched { host.targets[id] = nil }
    touched.removeAll()
    live.removeAll()
  }

  private func resizeNeighbors(_ host: Host) async {
    let changes = projection?.kind == .resize ? projection?.changes ?? [:] : [:]
    await withTaskGroup(of: (String, CGRect?).self) { group in
      for id in Set(changes.keys).union(touched) {
        guard id != grabbed, let window = host.native[id], host.jobs[id] == nil,
          host.settings.liveResizeApps.contains(window.bundle),
          let frame = changes[id] ?? host.targets[id], live[id] != frame
        else { continue }
        touched.insert(id)
        group.addTask { (id, await window.resizeLive(to: frame)) }
      }
      for await (id, frame) in group where touched.contains(id) {
        if let frame { live[id] = frame }
      }
    }
  }
}

extension NativeWindow {
  @concurrent func dragFrame() async -> CGRect? { presentedFrame ?? element.axFrame }

  @concurrent func resizeLive(to frame: CGRect) async -> CGRect? {
    guard !Task.isCancelled, let actual = element.axFrame else { return nil }
    if actual.size != frame.size { _ = element.setSize(frame.size) }
    if !Task.isCancelled, actual.origin != frame.origin { _ = element.setPosition(frame.origin) }
    return element.axFrame
  }
}
