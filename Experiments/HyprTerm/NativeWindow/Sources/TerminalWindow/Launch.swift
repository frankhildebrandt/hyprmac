public enum Launch: Sendable {
  case interactive
  case smoke

  /// Register only as a process-local fallback. Explicit user preferences take precedence.
  public var inputDefaults: [String: Bool] {
    self == .interactive ? ["ApplePressAndHoldEnabled": false] : [:]
  }

  public init?(arguments: [String]) {
    switch arguments {
    case []: self = .interactive
    case ["--smoke"]: self = .smoke
    default: return nil
    }
  }
}
