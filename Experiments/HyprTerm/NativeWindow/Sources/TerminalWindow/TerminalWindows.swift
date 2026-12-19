@MainActor public protocol ManagedTerminalWindow: AnyObject {
  var focused: Bool { get }
  func requestClose() -> Bool
}

@MainActor public final class TerminalWindows<Window: ManagedTerminalWindow> {
  public private(set) var windows: [Window] = []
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
    windows.append(window)
  }

  public func closed(_ window: Window) {
    windows.removeAll { $0 === window }
    if quitting === window {
      quitting = nil
      _ = requestQuit()
    }
  }

  public func closeFocused() -> Bool {
    quitting == nil && focused?.requestClose() == true
  }

  public func keptOpen(_ window: Window) {
    if quitting === window { quitting = nil }
  }

  /// Allow AppKit to terminate only once every session has finished its own close check.
  public func requestQuit() -> Bool {
    if isEmpty { return true }
    if opening == 0, quitting == nil, let next = focused ?? windows.last, next.requestClose() {
      quitting = next
    }
    return false
  }
}
