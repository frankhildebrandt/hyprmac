import AppKit
import HyprIPC
import VTSession

/// Read the pasteboard only on an explicit paste, and leave it alone on an empty copy.
@MainActor public final class TerminalEditor {
  public enum Warning: Sendable {
    case confirm(String)
    case tooLarge
  }

  private let session: WindowSession
  private let pasteboard: NSPasteboard
  private let openLink: @MainActor @Sendable (TerminalLink) -> Void
  private let warning: @MainActor @Sendable (Warning) -> Void
  private var pressedLink: TerminalLink?
  private var last: Task<Void, Never>?

  public init(
    session: WindowSession, pasteboard: NSPasteboard = .general,
    openLink: @MainActor @escaping @Sendable (TerminalLink) -> Void = { _ in },
    warning: @MainActor @escaping @Sendable (Warning) -> Void
  ) {
    self.session = session
    self.pasteboard = pasteboard
    self.openLink = openLink
    self.warning = warning
  }

  /// A copy crosses to the PTY queue. A following paste or keystroke must not overtake it.
  @discardableResult
  private func enqueue(_ action: @MainActor @escaping () async -> Void) -> Task<Void, Never> {
    let task = Task.immediate { [last] in
      await last?.value
      await action()
    }
    last = task
    return task
  }

  func link(at point: CGPoint) async -> TerminalLink? {
    await session.link(at: point)
  }

  func pressLink(at point: CGPoint) {
    enqueue { [weak self, session] in self?.pressedLink = await session.link(at: point) }
  }

  /// A program may rewrite the cell between mouse-down and mouse-up.
  func releaseLink(at point: CGPoint?) {
    enqueue { [weak self, session] in
      guard let self, let original = pressedLink else { return }
      pressedLink = nil
      guard let point, let link = await session.link(at: point), link == original else { return }
      openLink(link)
    }
  }

  public func select(_ action: Terminal.SelectionEvent, x: Double, y: Double) {
    pointer(.init(action: action, button: .left, point: CGPoint(x: x, y: y), modifiers: .shift))
  }

  func pointer(_ gesture: PointerGesture) {
    enqueue { [session] in session.pointer(gesture) }
  }

  public func scroll(_ command: TerminalScrollCommand) {
    enqueue { [session] in session.scroll(command) }
  }

  func wheel(_ gesture: WheelGesture) {
    enqueue { [session] in session.wheel(gesture) }
  }

  public func send(_ input: TerminalInput) {
    enqueue { [session] in session.send(input) }
  }

  @discardableResult
  public func copy() -> Task<Void, Never> {
    enqueue { [session, pasteboard] in
      let previous = pasteboard.changeCount
      guard let text = await session.selectedText, !text.isEmpty,
        pasteboard.changeCount == previous
      else { return }
      pasteboard.clearContents()
      pasteboard.setString(text, forType: .string)
    }
  }

  public func paste() {
    enqueue { [session, pasteboard, warning] in
      guard let text = pasteboard.string(forType: .string), !text.isEmpty else { return }
      session.paste(text, confirmed: false, warning: warning)
    }
  }

  public func confirmPaste(_ text: String) {
    session.paste(text, confirmed: true, warning: warning)
  }
}
