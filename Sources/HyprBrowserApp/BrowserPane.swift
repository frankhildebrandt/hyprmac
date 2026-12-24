import AppKit
import HyprBrowserKit
import HyprWindowing
import SwiftUI

@MainActor final class BrowserPane: NSObject, NSWindowDelegate {
  let scene: BrowserScene
  let window: NSWindow
  var didFocus: ((UUID) -> Void)?

  init(scene: BrowserScene, count: Int, saveFrame: Bool) {
    self.scene = scene
    window = NSWindow(
      contentRect: NSRect(x: 0, y: 0, width: 1060, height: 720),
      styleMask: [.titled, .closable, .miniaturizable, .resizable],
      backing: .buffered, defer: true)
    super.init()
    window.isReleasedWhenClosed = false
    window.identifier = NSUserInterfaceItemIdentifier(scene.window.id.uuidString)
    window.isRestorable = false
    if saveFrame { window.setFrameAutosaveName("HyprBrowser." + scene.window.id.uuidString) }
    let view = NSHostingView(rootView: BrowserView(scene: scene))
    view.sizingOptions = []
    window.contentView = view
    window.delegate = self
    if !saveFrame || !window.setFrameUsingName(window.frameAutosaveName) {
      window.center()
      let offset = CGFloat(count % 8) * 24
      window.setFrameTopLeftPoint(
        NSPoint(x: window.frame.minX + offset, y: window.frame.maxY - offset))
    }
    refresh()
  }

  func refresh() {
    let identity = scene.window.name ?? "HyprBrowser"
    window.title = scene.selected.map { "\(scene.tabTitle($0)) · \(identity)" } ?? identity
    let sidebar = scene.mode == .vertical ? scene.settings.sidebarWidth : 0
    window.contentMinSize = NSSize(width: max(540, sidebar + 260), height: 320)
  }

  var titleBarHidden: Bool { window.hyprTitleBarHidden }

  func setTiled(_ tiled: Bool) {
    guard scene.tiled != tiled else { return }
    scene.tiled = tiled
    window.setHyprTiled(tiled)
  }

  func focus() {
    if window.isMiniaturized { window.deminiaturize(nil) }
    NSApp.activate()
    window.makeKeyAndOrderFront(nil)
  }

  func toggle() {
    if window.isVisible && !window.isMiniaturized && !NSApp.isHidden {
      window.orderOut(nil)
    } else {
      NSApp.unhide(nil)
      focus()
    }
  }

  func dispose() {
    window.delegate = nil
    window.close()
  }

  func windowDidBecomeKey(_ notification: Notification) {
    didFocus?(scene.window.id)
  }

  /// Close the window only after this AppKit callback has returned.
  func windowShouldClose(_ sender: NSWindow) -> Bool {
    Task { [weak self] in self?.scene.perform(.closeWindow) }
    return false
  }
}
