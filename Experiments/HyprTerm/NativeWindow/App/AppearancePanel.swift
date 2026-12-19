import AppKit
import HyprIPC
import SwiftUI
import TerminalWindow

/// Lazily present a single modeless inspector for this window's settings.
@MainActor final class AppearancePanel: NSObject, NSWindowDelegate {
  private let owner: NSWindow
  private let settings: WindowSettings
  private let preferences: AppearancePreferences
  private let tabs = AppearanceTabs()
  private var panel: NSPanel?

  init(owner: NSWindow, settings: WindowSettings, preferences: AppearancePreferences) {
    self.owner = owner
    self.settings = settings
    self.preferences = preferences
  }

  func menu(
    newWindow: @escaping () -> Void, session: @escaping (TerminalSessionCommand) -> Void,
    tool: @escaping (String) -> Void
  ) -> NSMenu {
    terminalMenu(
      settings, tabs: tabs, show: { [weak self] section in self?.show(section) },
      newWindow: newWindow, session: session, tool: tool)
  }

  func dismiss() { panel?.close() }

  var focused: Bool {
    NSApp.isActive && owner.attachedSheet == nil
      && (owner.isKeyWindow || panel?.isKeyWindow == true)
  }

  func show(_ section: AppearanceSection) {
    guard owner.isVisible, owner.attachedSheet == nil else { return }
    tabs.section = section
    if panel == nil { panel = makePanel() }
    panel?.makeKeyAndOrderFront(nil)
  }

  func windowWillClose(_ notification: Notification) {
    panel = nil
  }

  private func makePanel() -> NSPanel {
    let mask: NSWindow.StyleMask = [.titled, .closable, .utilityWindow]
    let screen = owner.screen ?? NSScreen.main
    let height =
      screen.map {
        NSWindow.contentRect(forFrameRect: $0.visibleFrame, styleMask: mask).height
      } ?? 566
    let size = NSSize(width: 504, height: min(566, height))
    let panel = NSPanel(
      contentRect: NSRect(origin: .zero, size: size), styleMask: mask, backing: .buffered,
      defer: false)
    panel.title = "HyprTerm · " + settings.text("Appearance")
    panel.isReleasedWhenClosed = false
    panel.isRestorable = false
    panel.isFloatingPanel = true
    panel.hidesOnDeactivate = true
    panel.collectionBehavior = [.fullScreenAuxiliary, .moveToActiveSpace]
    let view = NSHostingView(
      rootView: AppearanceSettings(
        settings: settings, preferences: preferences, tabs: tabs))
    view.sizingOptions = []
    view.frame = NSRect(origin: .zero, size: size)
    panel.contentView = view
    panel.delegate = self
    var frame = panel.frame
    frame.origin = NSPoint(
      x: owner.frame.midX - frame.width / 2, y: owner.frame.midY - frame.height / 2)
    panel.setFrame(panel.constrainFrameRect(frame, to: screen), display: false)
    return panel
  }
}
