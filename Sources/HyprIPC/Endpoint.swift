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

  package func call(_ line: String, session: UUID?, deadline: ContinuousClock.Instant? = nil)
    throws -> String
  {
    let root = directory(session: session)
    let socket = root.appendingPathComponent("control.sock")
    try Self.check(socket, type: S_IFSOCK)
    try Self.check(root, type: S_IFDIR)
    return try LocalSocket.call(socket.path, line: line, deadline: deadline)
  }

  /// Match LocalServer's private directory and socket, including every path component.
  private static func check(_ url: URL, type: mode_t) throws {
    var info = stat()
    guard fstatat(AT_FDCWD, url.path, &info, AT_SYMLINK_NOFOLLOW_ANY) == 0 else {
      throw CommandError("Cannot open local endpoint", unavailable: errno == ENOENT)
    }
    guard info.st_uid == getuid(), info.st_mode & S_IFMT == type, info.st_mode & 0o077 == 0 else {
      throw CommandError("Expected a private local endpoint")
    }
  }
}
