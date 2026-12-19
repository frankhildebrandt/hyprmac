import AppKit
import HyprWindowing
import Metal
import TerminalWindow

@MainActor final class InteractiveWindow: NSObject, NSWindowDelegate, ManagedTerminalWindow {
  private weak var application: TerminalApplication?
  private let settings: WindowSettings
  private let window: NSWindow
  let preferences: AppearancePreferences
  private(set) lazy var appearance = AppearancePanel(
    owner: window, settings: settings, preferences: preferences)
  private(set) lazy var menu = appearance.menu { [weak application] in application?.openWindow() }
  var focused: Bool { appearance.focused }
  private let view: TerminalView
  private lazy var tiling = WindowTiling(windowNumber: window.windowNumber) { [weak self] tiled in
    guard let self else { return }
    let editing = window.firstResponder === view
    window.setHyprTiled(tiled)
    if editing && window.firstResponder !== view { window.makeFirstResponder(view) }
  }
  private let close = SessionClose()
  private var session: WindowSession?
  private var backgroundMonitor: BackgroundMonitor?
  private(set) var failed = false
  private(set) lazy var alerts = TerminalAlerts(window: window, view: view, settings: settings)

  init(settings launch: WindowSettings, application: TerminalApplication) {
    self.application = application
    let preferences = AppearancePreferences(launch: launch.appearance)
    self.preferences = preferences
    let settings = launch.applying(preferences.value)
    self.settings = settings
    let size = NSRect(x: 0, y: 0, width: 900, height: 560)
    window = NSWindow(
      contentRect: size, styleMask: [.titled, .closable, .miniaturizable, .resizable],
      backing: .buffered, defer: false)
    view = TerminalView(frame: size, settings: settings)
    super.init()
    window.title = "HyprTerm"
    window.isReleasedWhenClosed = false
    window.isRestorable = false
    window.appearance = NSAppearance(named: .darkAqua)
    window.isOpaque = false
    window.backgroundColor = .clear
    window.contentMinSize = NSSize(width: 340, height: 190)
    window.contentView = view
    window.delegate = self
    window.center()
  }

  func show(shell: PTYProgram, after previous: InteractiveWindow?) {
    if let prior = previous?.window, prior.isVisible, !prior.isMiniaturized {
      let top = NSPoint(x: prior.frame.minX + 24, y: prior.frame.maxY - 24)
      if let screen = prior.screen, screen.visibleFrame.contains(top) {
        window.cascadeTopLeft(from: top)
      }
    }
    application?.focused(self)
    let drawables = view.drawables
    let session = WindowSession(
      program: shell, transparentBackground: true, appearance: preferences.value,
      display: { frame in
        guard let drawable = try? drawables.next(), drawable.texture.width == frame.grid.width,
          drawable.texture.height == frame.grid.height
        else { return }
        try frame.draw(into: drawable.texture) { $0.present(drawable) }
      },
      event: { [weak self] event in
        Task { @MainActor in self?.handle(event) }
      })
    self.session = session
    backgroundMonitor = BackgroundMonitor(settings: settings, session: session) {
      [weak self] style in
      self?.preferences.resolvedShader = style.shaderStyle.shader
      self?.view.setBackground(style)
    }
    preferences.changed = { [weak self] look in
      self?.session?.apply(look)
      self?.backgroundMonitor?.update(look)
    }
    view.editor = TerminalEditor(session: session) { [weak self] warning in
      guard let self, !failed else { return }
      alerts.showPasteWarning(warning)
    }
    view.resized = { session.resize(width: $0.width, height: $0.height, scale: $0.scale) }
    window.initialFirstResponder = view
    NSApp.activate()
    window.makeKeyAndOrderFront(nil)
    window.makeFirstResponder(view)
    tiling.start()
    updateVisibility()
    view.resized?(view.viewport)
  }

  func refreshTiling() { tiling.refresh() }

  func windowDidBecomeKey(_ notification: Notification) { application?.focused(self) }

  func windowDidChangeOcclusionState(_ notification: Notification) {
    updateVisibility()
  }

  private func updateVisibility() {
    let visible = window.occlusionState.contains(.visible)
    session?.setVisible(visible)
    backgroundMonitor?.setVisible(visible)
    view.updateBackground()
  }

  func windowShouldClose(_ sender: NSWindow) -> Bool {
    requestClose()
    return close.canTerminate
  }

  private func handle(_ event: WindowSession.Event) {
    switch event {
    case .stopped:
      close.stopped()
      backgroundMonitor?.setVisible(false)
      tiling.stop()
      appearance.dismiss()
      if let sheet = window.attachedSheet { window.endSheet(sheet) }
      window.delegate = nil
      window.close()
      window.contentView = nil
      application?.closed(self)
    case .failed, .inputOverflow:
      failed = true
      window.title =
        event == .inputOverflow
        ? settings.text("Input buffer full. Some input may be missing.")
        : settings.text("Terminal unavailable")
      requestClose()
    case .launchFailed:
      close.stopped()
      let alert = NSAlert()
      alert.messageText = settings.text("Terminal unavailable")
      alert.addButton(withTitle: settings.text("Close Window"))
      alert.beginSheetModal(for: window) { [weak self] _ in self?.session?.close() }
    }
  }

  @discardableResult func requestClose() -> Bool {
    guard let session, window.attachedSheet == nil, close.request() else { return false }
    Task {
      if await session.closeIfIdle() {
        _ = close.respond(end: true)
      } else if !close.canTerminate {
        confirmClose()
      }
    }
    return true
  }

  private func confirmClose() {
    if window.isMiniaturized { window.deminiaturize(nil) }
    let alert = NSAlert()
    alert.messageText = failed ? window.title : settings.text("End this temporary session?")
    alert.informativeText =
      failed
      ? settings.text(
        "Input and output have stopped. Keeping the window open preserves the last screen. Ending the session may stop programs and discard unsaved work."
      )
      : settings.text(
        "Closing disconnects the shell and may stop running programs. Unsaved work may be lost. You cannot resume this session."
      )
    alert.addButton(withTitle: settings.text("Keep Open"))
    alert.addButton(withTitle: settings.text("End Session")).hasDestructiveAction = true
    alert.beginSheetModal(for: window) { [weak self] response in
      guard let self, !close.canTerminate else { return }
      if close.respond(end: response == .alertSecondButtonReturn) {
        session?.close()
      } else {
        application?.keptOpen(self)
      }
    }
  }
}
