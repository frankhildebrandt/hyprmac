import Foundation

package enum Endpoint: Sendable {
  case desktop, browser, voice, avatar
  case terminal(pid_t)

  /// This invalidation carries no state. Clients read the private desktop socket.
  package static func tilingChanged(session: UUID?) -> Notification.Name {
    Notification.Name("de.frankhildebrandt.HyprMac.tiling." + (session?.uuidString ?? "user"))
  }

  /// A test session has a separate home for each process, including its own server lock.
  package func directory(session: UUID?) -> URL {
    let name: String
    switch self {
    case .desktop: name = "hyprmac"
    case .browser: name = "hyprbrowser"
    case .voice: name = "hyprvoice"
    case .avatar: name = "hypravatar"
    case .terminal(let pid):
      let owner = session?.uuidString ?? String(getuid())
      return URL(fileURLWithPath: "/private/tmp/hyprterm-\(owner)-\(pid)")
    }
    if let session { return URL(fileURLWithPath: "/private/tmp/\(name)-\(session.uuidString)") }
    return FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("." + name)
  }

  /// The peer may need the main actor or a Swift worker before it can reply.
  package func exchange(_ line: String, session: UUID?) async throws -> String {
    try await withCheckedThrowingContinuation { reply in
      DispatchQueue(label: "HyprIPC.client").async {
        reply.resume(with: Result { try call(line, session: session) })
      }
    }
  }

  package func call(_ line: String, session: UUID?) throws -> String {
    let socket = directory(session: session).appendingPathComponent("control.sock")
    return try LocalSocket.call(socket.path, line: line)
  }
}
