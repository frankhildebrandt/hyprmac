import Foundation

/// A launch via HyprMac waits for a single explicit request, even on a cold start.
public enum TerminalWindowCommand: Equatable, Sendable {
  case new
  case close
  case tool(TerminalToolCommand)

  package static let launchArguments = ["--await-window"]
  package var action: Action {
    switch self {
    case .new:
      Action("app.new_terminal", [], "Open a new HyprTerm window with its own temporary shell")
    case .close:
      Action("app.close_terminal", [], "Request a normal close of the active HyprTerm window")
    case .tool: TerminalToolCommand.action
    }
  }

  package static let actions = [Self.new.action, Self.close.action, TerminalToolCommand.action]

  package init?(_ args: [String]) throws {
    if args == [Self.new.action.name] {
      self = .new
    } else if args == [Self.close.action.name] {
      self = .close
    } else if args.count == 2, args[0] == TerminalToolCommand.action.name {
      self = .tool(try TerminalToolCommand(args[1]))
    } else {
      return nil
    }
  }

  /// Only retry a failed connection before delivery. A lost reply might mean a window already opened.
  package func send(to pid: pid_t, session: UUID? = nil) async throws {
    let deadline = ContinuousClock.now + .seconds(2)
    while true {
      do {
        try await deliver(to: pid, session: session)
        return
      } catch let error as CommandError where self != .close && error.unavailable && .now < deadline
      {
        try await Task.sleep(for: .milliseconds(50))
      }
    }
  }

  private func deliver(to pid: pid_t, session: UUID?) async throws {
    var request: Message = ["jsonrpc": "2.0", "id": 1, "method": action.name]
    if case .tool(let tool) = self { request["params"] = ["name": tool.name] }
    let line = try Wire.encode(request)
    let response: String = try await withCheckedThrowingContinuation { reply in
      DispatchQueue(label: "HyprIPC.terminal").async {
        reply.resume(with: Result { try Endpoint.terminal(pid).call(line, session: session) })
      }
    }
    let message = try Wire.decode(response)
    guard message["result"] as? [String: Bool] == ["accepted": true] else {
      let error = message["error"] as? Message
      throw CommandError(error?["message"] as? String ?? "Invalid HyprTerm response")
    }
  }
}
