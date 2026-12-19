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
  private let surfaces: TerminalLayers
  private let renderer = BackgroundRenderer()
  private var background: TerminalWindow.BackgroundStyle?
  private var animation: BackgroundAnimation?
  var drawables: Drawables { Drawables(layer: surfaces.text) }
  var resized: ((Viewport) -> Void)?
  var input: ((TerminalInput) -> Void)?
  var marked = NSAttributedString(string: "")

  init(frame: NSRect, settings: WindowSettings? = nil) {
    surfaces = TerminalLayers(settings: settings)
    super.init(frame: frame)
    layer = surfaces.root
    wantsLayer = true
    if let settings {
      setBackground(settings.background(in: nil))
      NSWorkspace.shared.notificationCenter.addObserver(
        self, selector: #selector(motionChanged(_:)),
        name: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification, object: nil)
    }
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
    updateBackground()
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
    surfaces.resize(
      in: bounds, pixels: CGSize(width: pixels.width, height: pixels.height), scale: pixels.scale)
    resized?(pixels)
    if animation != nil, stillBackground {
      updateBackground()
    }
  }

  @objc private func motionChanged(_ notification: Notification) { updateBackground() }

  private var stillBackground: Bool {
    background?.shaderStyle.settings["speed"] == 0
      || NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
  }

  func setBackground(_ style: TerminalWindow.BackgroundStyle) {
    guard background != style else { return }
    background = style
    animation?.update(visible: false, reduceMotion: false)
    animation = nil
    surfaces.apply(style)
    guard let clouds = surfaces.shaderLayer else { return }
    let target = Drawables(layer: clouds)
    animation = BackgroundAnimation { [renderer] time in
      try await renderer.draw(target, at: time, style: style.shaderStyle)
    }
    updateBackground()
  }

  func updateBackground() {
    animation?.update(
      visible: window?.occlusionState.contains(.visible) == true && !bounds.isEmpty,
      reduceMotion: stillBackground)
  }
}
