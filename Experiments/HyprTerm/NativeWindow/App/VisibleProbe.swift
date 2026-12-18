import AppKit
import QuartzCore
import TerminalWindow

/// Run the blocking PTY, shader compilation, drawable acquisition and verification off AppKit.
private actor VisibleProbe {
  nonisolated let queue = DispatchSerialQueue(label: "HyprTerm.smoke", qos: .userInitiated)
  nonisolated var unownedExecutor: UnownedSerialExecutor { queue.asUnownedSerialExecutor() }

  func run(
    start: CFTimeInterval, first: Viewport, drawables: Drawables,
    resize: @MainActor @Sendable () -> Viewport
  ) async throws -> String {
    guard let directory = Bundle.main.executableURL?.deletingLastPathComponent()
    else { throw WindowError.missingFixture }
    let probe = try SmokeProbe(
      fixture: directory.appending(path: "HyprTermFixture"),
      width: first.width, height: first.height, scale: first.scale)
    let presenter = SmokePresenter(drawables: drawables, probe: probe)
    let initial = probe.grid
    let snapshot = try presenter.present(since: start)
    let input = CACurrentMediaTime()
    try probe.echo()
    let echo = try presenter.present(since: input)
    let changed = CACurrentMediaTime()
    let second = await resize()
    guard first.scale == second.scale else { throw WindowError.invalidSize }
    try probe.reattach(width: second.width, height: second.height)
    let resumed = try presenter.present(since: changed)
    try probe.finish()
    return """
      snapshot=ok echo=ok resize=ok reattach=ok exit=ok scale=\(first.scale)
      grid=\(initial.columns)x\(initial.rows)->\(probe.grid.columns)x\(probe.grid.rows)
      main-to-submit-ms=\(snapshot.toSubmitMS) main-to-present-ms=\(snapshot.toPresentMS)
      input-to-submit-ms=\(echo.toSubmitMS) input-to-present-ms=\(echo.toPresentMS)
      resize-to-present-ms=\(resumed.toPresentMS)
      """
  }
}

@MainActor private final class ProbePanel: NSPanel {
  override var canBecomeKey: Bool { false }
  override var canBecomeMain: Bool { false }
}

@MainActor func runVisibleProbe(start: CFTimeInterval) async {
  let frame = NSRect(x: 40, y: 40, width: 640, height: 360)
  let panel = ProbePanel(
    contentRect: frame, styleMask: [.borderless, .nonactivatingPanel],
    backing: .buffered, defer: false)
  panel.isReleasedWhenClosed = false
  panel.isRestorable = false
  panel.animationBehavior = .none
  panel.hidesOnDeactivate = false
  panel.ignoresMouseEvents = true
  panel.level = .floating
  panel.collectionBehavior = [.transient, .ignoresCycle]
  panel.backgroundColor = .black
  let view = TerminalView(frame: NSRect(origin: .zero, size: frame.size))
  panel.contentView = view
  panel.orderFront(nil)
  do {
    let report = try await VisibleProbe().run(
      start: start, first: view.viewport, drawables: view.drawables
    ) {
      panel.setFrame(NSRect(x: 40, y: 40, width: 560, height: 300), display: false)
      return view.viewport
    }
    guard !panel.isKeyWindow, !NSApp.isActive else { throw WindowError.activated }
    panel.close()
    print(report)
    exit(0)
  } catch {
    panel.close()
    print("HyprTerm smoke failed: \(error)")
    exit(1)
  }
}
