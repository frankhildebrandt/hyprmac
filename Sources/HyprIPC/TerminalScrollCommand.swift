/// External commands only move the viewport. They can never send mouse bytes or arrow keys.
public enum TerminalScrollCommand: Equatable, Sendable {
  case top, bottom
  case rows(Int)

  package static let action = Action(
    "terminal.scroll", ["rows"],
    "Scroll the focused terminal by -10000…10000 nonzero rows, or go to top or bottom.",
    stringFields: ["rows"])

  package init(_ args: [String]) throws {
    guard args.count == 2, args.first == Self.action.name else {
      throw CommandError("Expected a HyprTerm scroll request")
    }
    switch args[1] {
    case "top": self = .top
    case "bottom": self = .bottom
    default:
      guard let rows = Int(args[1]), rows != 0, (-10_000...10_000).contains(rows) else {
        throw CommandError("Expected top, bottom or a nonzero row count from -10000 to 10000")
      }
      self = .rows(rows)
    }
  }
}
