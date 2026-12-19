/// A close check can finish after the shell exits. Only the outstanding decision may act.
public final class SessionClose {
  public enum Choice: Sendable { case background, cancel, end }
  private enum State { case open, confirming, confirmingEnd, background, ending, stopped }
  private var state = State.open

  public init() {}

  public var canTerminate: Bool { state == .stopped }
  public var inBackground: Bool { state == .background }
  public var choices: [Choice] {
    switch state {
    case .confirming: [.background, .cancel, .end]
    case .confirmingEnd: [.cancel, .end]
    default: []
    }
  }

  public func stopped() { state = .stopped }

  public func request(allowBackground: Bool = true) -> Bool {
    guard state == .open || (inBackground && !allowBackground) else { return false }
    state = allowBackground ? .confirming : .confirmingEnd
    return true
  }

  public func respond(_ choice: Choice) -> Choice? {
    guard choices.contains(choice) else { return nil }
    switch choice {
    case .end: state = .ending
    case .cancel: state = .open
    case .background: state = .background
    }
    return choice
  }

  public func reveal() {
    if inBackground { state = .open }
  }
}
