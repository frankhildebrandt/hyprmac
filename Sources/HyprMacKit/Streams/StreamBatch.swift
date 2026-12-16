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
    animation: Animation, active: [String: StreamPreview], image: (String) -> CGImage?
  ) {
    guard let top = NSScreen.screens.first?.frame.maxY else {
      tiles = [:]
      return
    }
    let titleBar = NSWindow.frameRect(forContentRect: .zero, styleMask: .titled).height
    var panels = active.values.map(\.panel)
    var tiles: [String: Tile] = [:]
    for (id, target) in changes {
      guard let window = windows[id],
        let actual = scene.uncoveredFrame(
          number: window.number, pid: window.pid, titleBarHeight: titleBar),
        !actual.matches(target) || active[id] != nil,
        animation.duration(actual, target) > 0,
        let screen = NSScreen.screens.first(where: {
          $0.visibleFrame.topLeftCoordinates(top: top).contains(actual.union(target))
        }),
        let snapshot = image(id)
      else { continue }
      let area = screen.visibleFrame.topLeftCoordinates(top: top)
      let existing = panels.first { $0.area == area }
      guard let panel = existing ?? StreamPanel(screen: screen, area: area) else { continue }
      if existing == nil { panels.append(panel) }
      tiles[id] = Tile(
        window: window, panel: panel, image: snapshot, actual: actual, target: target)
    }
    self.tiles = tiles
  }
}
