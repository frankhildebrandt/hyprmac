import AppKit

/// Resolve all images and panels before starting the shared Core Animation clock.
@MainActor
struct StreamBatch {
  struct Tile {
    let window: NativeWindow
    let panel: StreamPanel
    let image: CGImage
    let actual: CGRect
    let target: CGRect
  }

  let tiles: [String: Tile]

  init(
    changes: [String: CGRect], windows: [String: NativeWindow], scene: StreamScene,
    panels: [StreamPanel],
    animation: Animation, active: [String: StreamPreview], image: (String) -> CGImage?
  ) {
    let titleBar = NSWindow.frameRect(forContentRect: .zero, styleMask: .titled).height
    var tiles: [String: Tile] = [:]
    for (id, target) in changes {
      guard let window = windows[id],
        let actual = scene.uncoveredFrame(
          number: window.number, pid: window.pid, titleBarHeight: titleBar),
        !actual.matches(target) || active[id] != nil,
        animation.duration(actual, target) > 0,
        let panel = panels.first(where: { $0.area.contains(actual.union(target)) }),
        let snapshot = image(id)
      else { continue }
      tiles[id] = Tile(
        window: window, panel: panel, image: snapshot, actual: actual, target: target)
    }
    self.tiles = tiles
  }
}
