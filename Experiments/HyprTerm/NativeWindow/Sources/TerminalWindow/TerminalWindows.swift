import Foundation
import HyprIPC

/// The local picker also sees tool names. Only ID, number and state belong in socket replies.
public struct TerminalSessionInfo: Identifiable, Equatable, Sendable {
  public enum State: String, Sendable { case current, open, background }
  public let id: UUID
  public let number: Int
  public let state: State
  public let toolName: String?

  public init(id: UUID, number: Int, state: State, toolName: String? = nil) {
    self.id = id
    self.number = number
    self.state = state
    self.toolName = toolName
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
    let toolName: String?
  }

  private var entries: [Entry] = []
  private var nextNumber = 1
  public var windows: [Window] { entries.map(\.window) }
  public var sessions: [TerminalSessionInfo] {
    entries.reversed().map { entry in
      let window = entry.window
      return TerminalSessionInfo(
        id: entry.id, number: entry.number,
        state: window.inBackground ? .background : (window.focused ? .current : .open),
        toolName: entry.toolName)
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

  /// Resolve reuse on the main actor after loading settings, including simultaneous requests.
  @discardableResult
  public func finishOpening(for tool: TerminalTool? = nil, create: () -> Window?) -> Window? {
    guard opening > 0 else { return nil }
    opening -= 1
    if let tool, tool.reuse, let entry = entries.last(where: { $0.toolName == tool.name }) {
      _ = entry.window.reveal()
      return nil
    }
    guard let window = create() else { return nil }
    entries.append(Entry(number: nextNumber, window: window, toolName: tool?.name))
    nextNumber += 1
    return window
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
