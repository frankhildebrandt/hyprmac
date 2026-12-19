import AppKit
import VTSession

/// The focused terminal handles local editing through AppKit's responder chain.
@MainActor open class TerminalInputView: NSView {
  public var editor: TerminalEditor?
  private var linkOrigin: CGPoint?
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

  public func linkHint(for event: NSEvent) async -> TerminalLink? {
    guard event.modifierFlags.contains(.command), !Task.isCancelled else { return nil }
    return await editor?.link(at: backingLocation(event))
  }

  public override func mouseDown(with event: NSEvent) {
    guard editor != nil else { return }
    window?.makeFirstResponder(self)
    cancelLink()
    if event.modifierFlags.contains(.command) {
      let point = backingLocation(event)
      linkOrigin = point
      editor?.pressLink(at: point)
    } else {
      select(.press(clicks: event.clickCount), at: event)
    }
  }

  public override func mouseDragged(with event: NSEvent) {
    if let point = linkOrigin {
      cancelLink()
      editor?.select(.press(clicks: 1), x: point.x, y: point.y)
    }
    select(.drag, at: event)
  }

  public override func mouseUp(with event: NSEvent) {
    if linkOrigin != nil {
      linkOrigin = nil
      editor?.releaseLink(at: event.modifierFlags.contains(.command) ? backingLocation(event) : nil)
      return
    }
    select(.release, at: event)
  }

  public func cancelLink() {
    guard linkOrigin != nil else { return }
    linkOrigin = nil
    editor?.releaseLink(at: nil)
  }

  public override func resignFirstResponder() -> Bool {
    cancelLink()
    return super.resignFirstResponder()
  }

  public override func scrollWheel(with event: NSEvent) {
    cancelLink()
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
