import AppKit

extension NSWindow {
  private static var controls: [NSWindow.ButtonType] {
    [.closeButton, .miniaturizeButton, .zoomButton]
  }

  package var hyprTitleBarHidden: Bool {
    titleVisibility == .hidden && titlebarAppearsTransparent
      && styleMask.contains(.fullSizeContentView)
      && Self.controls.allSatisfy { standardWindowButton($0)?.isHidden != false }
  }

  /// Keep the native AX window and its outer frame when content fills the title bar.
  public func setHyprTiled(_ tiled: Bool) {
    guard tiled != hyprTitleBarHidden else { return }
    let original = frame
    if tiled {
      styleMask.insert(.fullSizeContentView)
    } else {
      styleMask.remove(.fullSizeContentView)
    }
    titleVisibility = tiled ? .hidden : .visible
    titlebarAppearsTransparent = tiled
    titlebarSeparatorStyle = tiled ? .none : .automatic
    for button in Self.controls {
      standardWindowButton(button)?.isHidden = tiled
    }
    if frame != original { setFrame(original, display: true) }
  }
}
