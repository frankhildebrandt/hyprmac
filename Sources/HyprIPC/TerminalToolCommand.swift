/// Only a name crosses the socket. HyprTerm alone resolves it in the personal Lua file.
public struct TerminalToolCommand: Equatable, Sendable {
  package static let action = Action(
    "app.open_terminal_tool", ["name"],
    "Open a named tool from the personal HyprTerm configuration.",
    stringFields: ["name"])
  public let name: String

  package init(_ name: String) throws {
    guard name.wholeMatch(of: /[A-Za-z0-9][A-Za-z0-9_.-]{0,63}/) != nil else {
      throw CommandError("Expected a HyprTerm tool name")
    }
    self.name = name
  }
}
