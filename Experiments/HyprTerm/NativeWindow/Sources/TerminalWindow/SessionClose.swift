/// Window close and application quit share one outstanding job check and confirmation.
public final class SessionClose {
  private enum State { case open, confirming, ending, stopped }
  private var state = State.open

  public init() {}

  public var canTerminate: Bool { state == .stopped }
  public func stopped() { state = .stopped }

  public func request() -> Bool {
    guard state == .open else { return false }
    state = .confirming
    return true
  }

  public func respond(end: Bool) -> Bool {
    guard state == .confirming else { return false }
    state = end ? .ending : .open
    return end
  }
}
