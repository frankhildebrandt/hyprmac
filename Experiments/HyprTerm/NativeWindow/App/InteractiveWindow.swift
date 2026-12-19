import AppKit
import HyprIPC
import HyprWindowing
import Metal
import TerminalWindow

@MainActor final class InteractiveWindow: NSObject, NSWindowDelegate, ManagedTerminalWindow {
  private weak var application: TerminalApplication?
  let settings: WindowSettings
  private let window: NSWindow
  let preferences: AppearancePreferences
  private(set) lazy var appearance = AppearancePanel(
    owner: window, settings: settings, preferences: preferences)
  private(set) lazy var menu = appearance.menu(
    newWindow: { [weak application] in application?.openWindow() },
    session: { [weak application] action in _ = application?.perform(action) },
    tool: { [weak application] name in application?.openWindow(tool: name) })
  var focused: Bool { !inBackground && appearance.focused }
  var inBackground: Bool { close.inBackground }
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
    let content = NSView(frame: size)
    view.autoresizingMask = [.width, .height]
    content.addSubview(view)
    window.acceptsMouseMovedEvents = true
    window.contentView = content
    window.delegate = self
    window.center()
  }

  func show(program: PTYProgram, after previous: InteractiveWindow?) {
    if let prior = previous?.window, prior.isVisible, !prior.isMiniaturized {
      let top = NSPoint(x: prior.frame.minX + 24, y: prior.frame.maxY - 24)
      if let screen = prior.screen, screen.visibleFrame.contains(top) {
        window.cascadeTopLeft(from: top)
      }
    }
    application?.focused(self)
    let drawables = view.drawables
    let session = WindowSession(
      program: program, transparentBackground: true, appearance: preferences.value,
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
    view.editor = TerminalEditor(
      session: session,
      openLink: { [weak self] link in
        guard let self, !failed, focused else { return }
        alerts.openLink(link)
      },
      warning: { [weak self] warning in
        guard let self, !failed else { return }
        alerts.showPasteWarning(warning)
      })
    view.resized = { session.resize(width: $0.width, height: $0.height, scale: $0.scale) }
    window.initialFirstResponder = view
    NSApp.activate()
    window.makeKeyAndOrderFront(nil)
    window.makeFirstResponder(view)
    tiling.start()
    updateVisibility()
    view.resized?(view.viewport)
  }

  func describe(in picker: SessionPicker, id: UUID) {
    guard let session else { return }
    Task { [weak picker] in
      let program = await session.foregroundProgram
      let path = await session.workingDirectory?.path ?? ""
      picker?.describe(
        id, program: program, directory: (path as NSString).abbreviatingWithTildeInPath)
    }
  }

  func showOverlay(_ overlay: NSView) {
    guard let content = window.contentView else { return }
    window.makeFirstResponder(nil)
    overlay.frame = content.bounds
    content.addSubview(overlay)
    window.makeKeyAndOrderFront(nil)
  }

  func returnToTerminal() {
    if window.isKeyWindow { window.makeFirstResponder(view) }
  }

  func refreshTiling() { tiling.refresh() }

  func windowDidBecomeKey(_ notification: Notification) { application?.focused(self) }

  func windowDidResignKey(_ notification: Notification) { view.cancelLink() }

  func windowDidChangeOcclusionState(_ notification: Notification) {
    updateVisibility()
  }

  private func updateVisibility() {
    let visible = !inBackground && window.isVisible && window.occlusionState.contains(.visible)
    session?.setVisible(visible)
    backgroundMonitor?.setVisible(visible)
    view.updateBackground()
  }

  func windowShouldClose(_ sender: NSWindow) -> Bool {
    if application?.cancelPicker() == true { return false }
    requestClose()
    return close.canTerminate
  }

  func scroll(_ command: TerminalScrollCommand) -> Bool {
    guard !failed, window.isKeyWindow, window.attachedSheet == nil, let editor = view.editor
    else { return false }
    editor.scroll(command)
    return true
  }

  func sendToBackground() -> Bool {
    guard focused, !failed, close.request(), close.respond(.background) != nil else { return false }
    hideWindow()
    return true
  }

  private func hideWindow() {
    appearance.dismiss()
    window.orderOut(nil)
    updateVisibility()
  }

  @discardableResult func reveal() -> Bool {
    guard !close.canTerminate, window.attachedSheet == nil else { return false }
    close.reveal()
    if window.isMiniaturized { window.deminiaturize(nil) }
    NSApp.activate()
    window.makeKeyAndOrderFront(nil)
    window.makeFirstResponder(view)
    refreshTiling()
    updateVisibility()
    return true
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
      if inBackground { reveal() }
      close.stopped()
      let alert = NSAlert()
      alert.messageText = settings.text("Terminal unavailable")
      alert.addButton(withTitle: settings.text("Close Window"))
      alert.beginSheetModal(for: window) { [weak self] _ in self?.session?.close() }
    }
  }

  @discardableResult func requestClose(quitting: Bool = false) -> Bool {
    guard let session, window.attachedSheet == nil,
      close.request(allowBackground: !quitting && !failed)
    else { return false }
    Task {
      if await session.closeIfIdle() {
        _ = close.respond(.end)
      } else if !close.canTerminate {
        confirmClose()
      }
    }
    return true
  }

  private func confirmClose() {
    if !window.isVisible || window.isMiniaturized { reveal() }
    alerts.confirmClose(choices: close.choices, failed: failed) { [weak self] choice in
      guard let self, let accepted = close.respond(choice) else { return }
      switch accepted {
      case .background: hideWindow()
      case .end: session?.close()
      case .cancel: application?.keptOpen(self)
      }
    }
  }
}
