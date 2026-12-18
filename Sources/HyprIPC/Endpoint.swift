import Foundation

package enum Endpoint: String, Sendable {
  case desktop = "hyprmac"
  case browser = "hyprbrowser"

  /// This invalidation carries no state. Clients read the private desktop socket.
  package static func tilingChanged(session: UUID?) -> Notification.Name {
    Notification.Name("de.frankhildebrandt.HyprMac.tiling." + (session?.uuidString ?? "user"))
  }

  /// A test session has a separate home for each process, including its own server lock.
  package func directory(session: UUID?) -> URL {
    if let session {
      return URL(fileURLWithPath: "/private/tmp/\(rawValue)-\(session.uuidString)")
    }
    return FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("." + rawValue)
  }

  package func call(_ line: String, session: UUID?) throws -> String {
    let socket = directory(session: session).appendingPathComponent("control.sock")
    return try LocalSocket.call(socket.path, line: line)
  }
}
