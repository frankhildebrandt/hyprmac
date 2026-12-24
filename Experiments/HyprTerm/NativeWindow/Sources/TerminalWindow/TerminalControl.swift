import Foundation
import HyprIPC

/// All windows share one private endpoint. It never carries clipboard or terminal data.
@MainActor public final class TerminalControl {
  public enum SessionReply: Sendable {
    case accepted
    case sessions([TerminalSessionInfo])
  }

  private var server: LocalServer?

  public init(
    session: UUID? = nil,
    window: @escaping @MainActor (TerminalWindowCommand) -> Bool = { _ in false },
    sessions: @escaping @MainActor (TerminalSessionCommand) -> SessionReply? = { _ in nil },
    scroll: @escaping @MainActor (TerminalScrollCommand) -> Bool = { _ in false },
    view: @escaping @MainActor (TerminalViewCommand) throws -> Bool = { _ in false },
    request: @escaping @MainActor (TerminalCommand) -> Bool
  ) throws {
    let directory = Endpoint.terminal(getpid()).directory(session: session)
    let actions = TerminalCommand.publicActions + TerminalWindowCommand.actions
    server = try LocalServer(directory: directory, temporary: true) { line in
      Wire.reply(line, commands: actions, app: .terminal) { args in
        if let update = try UpdateCommand(args, domain: "terminal") {
          return try DispatchQueue.main.sync { try AppUpdates.shared.perform(update) }
        }
        if let action = try TerminalWindowCommand(args) {
          guard DispatchQueue.main.sync(execute: { window(action) }) else {
            throw CommandError("HyprTerm window request declined")
          }
        } else if args[0].hasPrefix("terminal.session.") {
          let action = try TerminalSessionCommand(args)
          guard let result = DispatchQueue.main.sync(execute: { sessions(action) })
          else { throw CommandError("HyprTerm session unavailable") }
          if case .sessions(let entries) = result {
            return [
              "sessions": entries.map { entry in
                ["id": entry.id.uuidString, "number": entry.number, "state": entry.state.rawValue]
                  as Message
              }
            ]
          }
        } else if args[0] == TerminalScrollCommand.action.name {
          let action = try TerminalScrollCommand(args)
          guard DispatchQueue.main.sync(execute: { scroll(action) })
          else { throw CommandError("No focused HyprTerm window available for scrolling") }
        } else if let edit = TerminalCommand(rawValue: args[0]) {
          guard DispatchQueue.main.sync(execute: { request(edit) })
          else { throw CommandError("No focused HyprTerm window available for confirmation") }
        } else {
          let action = try TerminalViewCommand(args)
          guard try DispatchQueue.main.sync(execute: { try view(action) })
          else { throw CommandError("No focused HyprTerm window available for settings") }
        }
        return ["accepted": true]
      }
    }
  }

  public func stop() {
    guard let server else { return }
    self.server = nil
    server.stop()
  }
}
