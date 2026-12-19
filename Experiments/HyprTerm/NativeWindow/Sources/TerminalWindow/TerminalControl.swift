import Foundation
import HyprIPC

/// One private endpoint per window process. The socket never carries clipboard or terminal data.
@MainActor public final class TerminalControl {
  public typealias Command = TerminalCommand
  private var server: LocalServer?

  public init(
    session: UUID? = nil, request: @escaping @MainActor @Sendable (Command) -> Bool
  ) throws {
    let directory = Endpoint.terminal(getpid()).directory(session: session)
    server = try LocalServer(directory: directory, temporary: true) { line in
      Wire.reply(line, commands: Command.actions) { args in
        guard let action = Command(rawValue: args[0]),
          DispatchQueue.main.sync(execute: { request(action) })
        else { throw CommandError("No focused HyprTerm window available for confirmation") }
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
