public enum Launch: Sendable {
  case interactive
  case smoke

  public init?(arguments: [String]) {
    switch arguments {
    case []: self = .interactive
    case ["--smoke"]: self = .smoke
    default: return nil
    }
  }
}
