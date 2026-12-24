import Foundation

/// Local menu commands. Outside callers can only request a user-confirmed action.
public enum TerminalCommand: String, Sendable {
  case copy = "terminal.copy"
  case paste = "terminal.paste"

  package static let actions = [
    Action(copy.rawValue, [], "Ask to copy the active HyprTerm selection. Returns no text."),
    Action(
      paste.rawValue, [], "Ask to paste plain text into active HyprTerm. Requires confirmation."),
  ]

  package static let publicActions =
    actions + TerminalViewCommand.actions + TerminalSessionCommand.actions
    + [TerminalScrollCommand.action] + UpdateCommand.actions("terminal")
}
