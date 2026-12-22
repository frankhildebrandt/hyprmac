import AppKit
import HyprIPC
import HyprWindowing

/// The single stage window. HyprMac may tile it, then the stage fills the title bar as well.
@MainActor final class AvatarWindow {
  let stage: StageView
  private let window: NSWindow

  init(files: URL, remembersFrame: Bool) {
    stage = StageView(files: files)
    window = NSWindow(
      contentRect: CGRect(x: 0, y: 0, width: 960, height: 640),
      styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: false
    )
    window.title = "HyprAvatar"
    window.isReleasedWhenClosed = false
    window.contentMinSize = CGSize(width: 240, height: 240)
    window.contentView = stage.view
    window.center()
    if remembersFrame { window.setFrameAutosaveName("Stage") }
  }

  var isKey: Bool { window.isKeyWindow }

  var activity: Message {
    var message: Message = [
      "stage": stage.phase.label, "tiled": window.hyprTitleBarHidden,
      "visible": window.isVisible && !window.isMiniaturized && !NSApp.isHidden,
    ]
    if case .failed(let reason) = stage.phase { message["stageError"] = reason }
    return message
  }

  func show() { window.makeKeyAndOrderFront(nil) }

  func activate() {
    if window.isMiniaturized { window.deminiaturize(nil) }
    show()
    NSApp.activate()
  }

  func applyTiles(_ numbers: Set<Int>) {
    window.setHyprTiled(numbers.contains(window.windowNumber))
  }
}
