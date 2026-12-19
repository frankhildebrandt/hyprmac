import AppKit
import VTSession

/// The focused terminal handles local editing through AppKit's responder chain.
@MainActor open class TerminalInputView: NSView {
  public var editor: TerminalEditor?
  var marked = NSAttributedString(string: "")

  public override var acceptsFirstResponder: Bool { editor != nil }

  public override func keyDown(with event: NSEvent) {
    let flags = event.modifierFlags
    guard let editor, !flags.contains(.command) else {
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
      editor.send(key)
    }
  }

  public override func insertText(_ value: Any) {
    insertText(value, replacementRange: NSRange(location: NSNotFound, length: 0))
  }

  @objc public func copy(_ sender: Any?) { editor?.copy() }

  @objc public func paste(_ sender: Any?) {
    if hasMarkedText() {
      inputContext?.discardMarkedText()
      unmarkText()
    }
    editor?.paste()
  }

  public override func mouseDown(with event: NSEvent) {
    guard editor != nil else { return }
    window?.makeFirstResponder(self)
    select(.press(clicks: event.clickCount), at: event)
  }

  public override func mouseDragged(with event: NSEvent) {
    select(.drag, at: event)
  }

  public override func mouseUp(with event: NSEvent) {
    select(.release, at: event)
  }

  public override func scrollWheel(with event: NSEvent) {
    editor?.wheel(
      WheelGesture(
        event: event, point: backingLocation(event),
        scale: Double(window?.backingScaleFactor ?? 1)))
  }

  private func select(_ action: Terminal.SelectionEvent, at event: NSEvent) {
    let point = backingLocation(event)
    editor?.select(action, x: point.x, y: point.y)
  }

  func backingLocation(_ event: NSEvent) -> CGPoint {
    let point = convertToBacking(convert(event.locationInWindow, from: nil))
    let pixels = convertToBacking(bounds)
    return CGPoint(x: point.x - pixels.minX, y: pixels.maxY - point.y)
  }
}
