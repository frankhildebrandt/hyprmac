import Foundation

/// Select a live session by opaque ID. No command reads the PTY or answers a close prompt.
public enum TerminalSessionCommand: Equatable, Sendable {
  case show
  case background
  case list
  case activate(UUID)

  package static let showName = "terminal.session.show"
  package static let backgroundName = "terminal.session.background"
  package static let actions = [
    Action(showName, [], "Show the HyprTerm session picker without starting another shell."),
    Action(backgroundName, [], "Keep the focused HyprTerm session running in the background."),
    Action("terminal.session.list", [], "List live session IDs, numbers and visibility only."),
    Action(
      "terminal.session.activate", ["id"], "Focus or restore the session with this UUID.",
      stringFields: ["id"]),
  ]

  package init(_ args: [String]) throws {
    if args == [Self.showName] {
      self = .show
    } else if args == [Self.backgroundName] {
      self = .background
    } else if args == ["terminal.session.list"] {
      self = .list
    } else if args.count == 2, args[0] == "terminal.session.activate",
      let id = UUID(uuidString: args[1])
    {
      self = .activate(id)
    } else {
      throw CommandError("Invalid HyprTerm session request")
    }
  }
}
