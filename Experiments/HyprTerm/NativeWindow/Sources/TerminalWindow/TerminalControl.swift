import Foundation
import HyprIPC

/// One private endpoint per window process. The socket never carries clipboard or terminal data.
@MainActor public final class TerminalControl {
  public typealias Command = TerminalCommand
  private var server: LocalServer?

  public init(
    session: UUID? = nil, view: (@MainActor @Sendable (TerminalViewCommand) throws -> Bool)? = nil,
    request: @escaping @MainActor @Sendable (Command) -> Bool
  ) throws {
    let directory = Endpoint.terminal(getpid()).directory(session: session)
    server = try LocalServer(directory: directory, temporary: true) { line in
      Wire.reply(line, commands: Command.actions + TerminalViewCommand.actions) { args in
        if let edit = Command(rawValue: args[0]) {
          guard DispatchQueue.main.sync(execute: { request(edit) })
          else { throw CommandError("No focused HyprTerm window available for confirmation") }
        } else {
          guard let view else { throw CommandError("No appearance settings available") }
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
