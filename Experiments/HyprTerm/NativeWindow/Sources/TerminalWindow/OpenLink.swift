import Foundation
import HyprIPC

extension TerminalLink {
  /// Start HyprBrowser only after a failed connection. Never repeat a delivered request.
  @MainActor public func open(
    in target: BrowserLinkTarget, confirmed: Bool = false, session: UUID? = nil,
    launch: @MainActor () async throws -> Void
  ) async throws {
    guard !needsConfirmation || confirmed else {
      throw CommandError("Confirm the link destination before opening it")
    }
    let line = try Wire.encode([
      "jsonrpc": "2.0", "id": 1, "method": "browser.link.open",
      "params": ["target": target.rawValue, "url": address],
    ])
    var deadline: ContinuousClock.Instant?
    while true {
      try Task.checkCancellation()
      do {
        let reply = try await Endpoint.browser.exchange(line, session: session)
        let message = try Wire.decode(reply)
        guard message["id"] as? Int == 1, message["error"] == nil,
          let result = message["result"] as? Message,
          let window = result["window"] as? String, UUID(uuidString: window) != nil,
          let tab = result["tab"] as? String, UUID(uuidString: tab) != nil
        else { throw CommandError("HyprBrowser did not confirm the new tab") }
        return
      } catch let error as CommandError where error.unavailable {
        if let deadline {
          guard .now < deadline else { throw error }
          try await Task.sleep(for: .milliseconds(50))
        } else {
          try await launch()
          deadline = .now + .seconds(3)
        }
      }
    }
  }
}
