import AppKit
import Metal
import QuartzCore
import TerminalWindow

struct Viewport: Equatable, Sendable {
  let width: Int
  let height: Int
  let scale: Double
}

/// Only nextDrawable crosses queues. AppKit owns the layer and all geometry changes.
struct Drawables: @unchecked Sendable {
  fileprivate let layer: CAMetalLayer

  func next() throws -> CAMetalDrawable {
    guard let drawable = layer.nextDrawable() else { throw WindowError.noDrawable }
    return drawable
  }
}

enum WindowError: Error {
  case noDrawable, noPresentation, invalidSize, missingFixture, activated
}

@MainActor final class TerminalView: NSView {
  private let metal = CAMetalLayer()
  var drawables: Drawables { Drawables(layer: metal) }
  var resized: ((Viewport) -> Void)?
  var input: ((TerminalInput) -> Void)?
  var marked = NSAttributedString(string: "")

  override init(frame: NSRect) {
    super.init(frame: frame)
    metal.pixelFormat = .bgra8Unorm
    metal.device = MTLCreateSystemDefaultDevice()
    metal.framebufferOnly = false
    metal.colorspace = CGColorSpace(name: CGColorSpace.displayP3)
    metal.contentsGravity = .topLeft
    metal.isOpaque = true
    metal.allowsNextDrawableTimeout = true
    layer = metal
    wantsLayer = true
  }

  required init?(coder: NSCoder) { nil }

  override var acceptsFirstResponder: Bool { input != nil }

  override func keyDown(with event: NSEvent) {
    let flags = event.modifierFlags
    guard let input, !flags.contains(.command) else {
      super.keyDown(with: event)
      return
    }
    if TerminalInput.needsComposition(event.characters, control: flags.contains(.control)) {
      interpretKeyEvents([event])
      return
    }
    let composing = hasMarkedText()
    if composing {
      inputContext?.discardMarkedText()
      unmarkText()
    }
    if let key = TerminalInput(
      characters: event.characters, ignoringModifiers: event.charactersIgnoringModifiers,
      control: flags.contains(.control), command: false, hasMarkedText: composing)
    {
      input(key)
    }
  }

  override func insertText(_ value: Any) {
    insertText(value, replacementRange: NSRange(location: NSNotFound, length: 0))
  }

  override func setFrameSize(_ newSize: NSSize) {
    super.setFrameSize(newSize)
    updateViewport()
  }

  override func viewDidMoveToWindow() {
    super.viewDidMoveToWindow()
    updateViewport()
  }

  override func viewDidChangeBackingProperties() {
    super.viewDidChangeBackingProperties()
    updateViewport()
  }

  var viewport: Viewport {
    let size = convertToBacking(bounds).size
    return Viewport(
      width: Int(size.width.rounded()), height: Int(size.height.rounded()),
      scale: Double(window?.backingScaleFactor ?? 1))
  }

  private func updateViewport() {
    guard window != nil else { return }
    let pixels = viewport
    guard pixels.width > 0, pixels.height > 0 else { return }
    CATransaction.begin()
    CATransaction.setDisableActions(true)
    metal.contentsScale = pixels.scale
    metal.drawableSize = CGSize(width: pixels.width, height: pixels.height)
    CATransaction.commit()
    resized?(pixels)
  }
}
