import Foundation

/// A launch via HyprMac waits for a single explicit request, even on a cold start.
public enum TerminalWindowCommand: String, Sendable {
  case new = "app.new_terminal"
  case close = "app.close_terminal"

  package static let launchArguments = ["--await-window"]
  package var action: Action {
    switch self {
    case .new: Action(rawValue, [], "Open a new HyprTerm window with its own temporary shell")
    case .close: Action(rawValue, [], "Request a normal close of the active HyprTerm window")
    }
  }

  /// Only retry a failed connection before delivery. A lost reply might mean a window already opened.
  package func send(to pid: pid_t, session: UUID? = nil) async throws {
    let deadline = ContinuousClock.now + .seconds(2)
    while true {
      do {
        try await deliver(to: pid, session: session)
        return
      } catch let error as CommandError where self == .new && error.unavailable && .now < deadline {
        try await Task.sleep(for: .milliseconds(50))
      }
    }
  }

  private func deliver(to pid: pid_t, session: UUID?) async throws {
    let line = try Wire.encode(["jsonrpc": "2.0", "id": 1, "method": rawValue])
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
