import Foundation
import HyprIPC

/// Public metadata for the selector and the socket. Never expose titles, argv or terminal text.
public struct TerminalSessionInfo: Identifiable, Equatable, Sendable {
  public enum State: String, Sendable { case current, open, background }
  public let id: UUID
  public let number: Int
  public let state: State

  public init(id: UUID, number: Int, state: State) {
    self.id = id
    self.number = number
    self.state = state
  }
}

@MainActor public protocol ManagedTerminalWindow: AnyObject {
  var focused: Bool { get }
  var inBackground: Bool { get }
  func sendToBackground() -> Bool
  func reveal() -> Bool
  func requestClose(quitting: Bool) -> Bool
}

@MainActor public final class TerminalWindows<Window: ManagedTerminalWindow> {
  private struct Entry {
    let id = UUID()
    let number: Int
    let window: Window
  }

  private var entries: [Entry] = []
  private var nextNumber = 1
  public var windows: [Window] { entries.map(\.window) }
  public var sessions: [TerminalSessionInfo] {
    entries.reversed().map { entry in
      let window = entry.window
      return TerminalSessionInfo(
        id: entry.id, number: entry.number,
        state: window.inBackground ? .background : (window.focused ? .current : .open))
    }
  }

  public var shouldShowPickerOnReopen: Bool {
    !entries.isEmpty && opening == 0 && quitting == nil && windows.allSatisfy(\.inBackground)
  }

  public func backgroundFocused() -> Bool {
    quitting == nil && focused?.sendToBackground() == true
  }

  public func activate(_ id: UUID) -> Bool {
    quitting == nil && window(for: id)?.reveal() == true
  }

  public func didFocus(_ window: Window) {
    guard entries.last?.window !== window,
      let index = entries.firstIndex(where: { $0.window === window })
    else { return }
    let entry = entries.remove(at: index)
    entries.append(entry)
  }

  public func id(for window: Window) -> UUID? {
    entries.first { $0.window === window }?.id
  }

  public func window(for id: UUID) -> Window? {
    entries.first { $0.id == id }?.window
  }

  public var focused: Window? { windows.first(where: \.focused) }
  public var isEmpty: Bool { windows.isEmpty && opening == 0 }
  private var opening = 0
  private var quitting: Window?

  public init() {}

  public func beginOpening() -> Bool {
    guard quitting == nil else { return false }
    opening += 1
    return true
  }

  public func opened(_ window: Window) {
    opening -= 1
    entries.append(Entry(number: nextNumber, window: window))
    nextNumber += 1
  }

  public func closed(_ window: Window) {
    entries.removeAll { $0.window === window }
    if quitting === window {
      quitting = nil
      _ = requestQuit()
    }
  }

  public func closeFocused() -> Bool {
    quitting == nil && focused?.requestClose(quitting: false) == true
  }

  public func keptOpen(_ window: Window) {
    if quitting === window { quitting = nil }
  }

  /// Allow AppKit to terminate only once every session has finished its own close check.
  public func requestQuit() -> Bool {
    if isEmpty { return true }
    if opening == 0, quitting == nil, let next = focused ?? windows.last,
      next.requestClose(quitting: true)
    {
      quitting = next
    }
    return false
  }
}

extension TerminalWindows {
  public func perform(_ command: TerminalSessionCommand, show: () -> Bool) -> TerminalControl
    .SessionReply?
  {
    guard quitting == nil else { return nil }
    switch command {
    case .list: return .sessions(sessions)
    case .activate(let id): return activate(id) ? .accepted : nil
    case .show: return show() ? .accepted : nil
    case .background: return backgroundFocused() ? .accepted : nil
    }
  }
}
