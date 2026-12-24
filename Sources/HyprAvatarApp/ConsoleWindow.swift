import AppKit
import HyprWindowing
import SwiftUI

/// The window of the director's console. It lies beside the stage, so that the audience does not see it.
@MainActor final class ConsoleWindow: NSObject, NSWindowDelegate {
  private final class Window: NSWindow {
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
      super.performKeyEquivalent(with: event) || event.edit(from: self)
    }
  }

  private let console: Console
  private let remembersFrame: Bool
  private let close: () -> Void
  /// Missing until somebody opens the console.
  private var window: NSWindow?

  init(_ console: Console, remembersFrame: Bool, close: @escaping () -> Void) {
    (self.console, self.remembersFrame, self.close) = (console, remembersFrame, close)
  }

  /// Whether the shortcuts of the stage apply here. While somebody writes, all keys belong to the text.
  var takesShortcuts: Bool {
    guard let window else { return false }
    return window.isKeyWindow && !(window.firstResponder is NSText)
  }

  func show() {
    let window = window ?? make()
    self.window = window
    window.title = console.stage?.console.title ?? ""
    if window.isMiniaturized { window.deminiaturize(nil) }
    window.makeKeyAndOrderFront(nil)
    NSApp.activate()
  }

  func hide() { window?.orderOut(nil) }

  func applyTiles(_ numbers: Set<Int>) {
    guard let window else { return }
    window.setHyprTiled(numbers.contains(window.windowNumber))
  }

  /// The close button sends the command, which then hides the window.
  func windowShouldClose(_ sender: NSWindow) -> Bool {
    close()
    return false
  }

  private func make() -> NSWindow {
    let window = Window(
      contentRect: CGRect(x: 0, y: 0, width: 880, height: 760),
      styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: false
    )
    window.isReleasedWhenClosed = false
    window.delegate = self
    window.appearance = NSAppearance(named: .darkAqua)
    window.backgroundColor = NSColor(.holoWall)
    let content = NSHostingView(rootView: ConsoleView(console: console))
    content.sizingOptions = []
    window.contentView = content
    window.contentMinSize = CGSize(width: 340, height: 320)
    window.center()
    if remembersFrame { window.setFrameAutosaveName("Console") }
    return window
  }
}
