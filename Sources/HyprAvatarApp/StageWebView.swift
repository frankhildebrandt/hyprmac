import WebKit

/// The stage has nothing to click, so all of it moves the window. A tiled one has no title bar.
@MainActor final class StageWebView: WKWebView {
  var drag: (NSEvent) -> Void = { $0.window?.performDrag(with: $0) }

  override func mouseDown(with event: NSEvent) { drag(event) }

  /// Move the window without having to activate it first.
  override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}
