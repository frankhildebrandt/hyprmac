import AppKit
import SwiftUI
import TerminalWindow

/// There is only one picker, even when the Dock opens it without a visible terminal.
@MainActor final class SessionPresentation {
  private final class Panel: NSPanel {
    override var canBecomeKey: Bool { true }
  }

  private var picker: SessionPicker?
  private var panel: NSPanel?
  private var host: NSView?
  private weak var owner: InteractiveWindow?
  var isOpen: Bool { picker != nil }

  func isOwner(_ window: InteractiveWindow) -> Bool { owner === window }

  func show(_ group: TerminalWindows<InteractiveWindow>) -> Bool {
    if isOpen { return true }
    let source = group.focused
    guard let settings = (source ?? group.windows.last)?.settings else { return false }
    let sessions = group.sessions
    let picker = SessionPicker(sessions: sessions)
    self.picker = picker
    owner = source
    source?.appearance.dismiss()
    let content = SessionChooser(
      picker: picker, settings: settings, standalone: source == nil
    ) { [weak self, weak picker, weak group] id in
      guard let self, let picker, self.picker === picker else { return }
      dismiss()
      if let id { _ = group?.activate(id) }
    }
    let view = NSHostingView(rootView: content)
    view.sizingOptions = []
    view.autoresizingMask = [.width, .height]
    host = view
    if let source {
      source.showOverlay(view)
    } else {
      presentStandalone(view, count: sessions.count)
    }
    for session in sessions {
      group.window(for: session.id)?.describe(in: picker, id: session.id)
    }
    return true
  }

  func dismiss() {
    guard isOpen else { return }
    picker = nil
    host?.removeFromSuperview()
    host = nil
    panel?.close()
    panel = nil
    owner?.returnToTerminal()
    owner = nil
  }

  func removed(_ window: InteractiveWindow, id: UUID) {
    if owner === window { dismiss() } else { picker?.remove(id) }
  }

  private func presentStandalone(_ view: NSView, count: Int) {
    let frame = NSRect(x: 0, y: 0, width: 620, height: 68 + min(count, 8) * 50)
    let panel = Panel(
      contentRect: frame, styleMask: [.borderless], backing: .buffered, defer: false)
    self.panel = panel
    panel.isReleasedWhenClosed = false
    panel.isRestorable = false
    panel.isOpaque = false
    panel.backgroundColor = .clear
    panel.isFloatingPanel = true
    panel.collectionBehavior = [.fullScreenAuxiliary, .moveToActiveSpace]
    panel.contentView = view
    panel.center()
    NSApp.activate()
    panel.makeKeyAndOrderFront(nil)
  }
}
