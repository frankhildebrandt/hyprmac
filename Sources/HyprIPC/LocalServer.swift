import Darwin
import Foundation

package final class LocalServer {
  private let source: DispatchSourceRead
  private let stopped = DispatchGroup()
  private let replies: DispatchGroup

  /// Each connection gets its own queue so blocked callers on the global pool cannot starve replies.
  package convenience init(
    directory: URL, temporary: Bool = false, handler: @escaping @Sendable (String) -> String?
  ) throws {
    let replies = DispatchGroup()
    try self.init(
      directory: directory, temporary: temporary, replies: replies,
      connection: { client in
        guard let line = try? LocalSocket.readLine(client) else { return }
        replies.enter()
        defer { replies.leave() }
        if let response = handler(line) { try? LocalSocket.send(response, to: client) }
      })
  }

  init(
    directory: URL, temporary: Bool, replies: DispatchGroup = DispatchGroup(),
    connection: @escaping @Sendable (Int32) -> Void
  ) throws {
    self.replies = replies
    let root = directory.path
    if mkdir(root, 0o700) != 0 && errno != EEXIST {
      throw CommandError("Cannot create runtime directory")
    }
    var info = stat()
    guard lstat(root, &info) == 0, info.st_uid == getuid(), (info.st_mode & S_IFMT) == S_IFDIR,
      info.st_mode & 0o077 == 0
    else { throw CommandError("Expected private directory with mode 0700") }
    let path = directory.appendingPathComponent("control.sock").path
    let lockPath = root + "/server.lock"
    let lock = Darwin.open(lockPath, O_CREAT | O_RDWR | O_CLOEXEC | O_NOFOLLOW, 0o600)
    guard lock >= 0, flock(lock, LOCK_EX | LOCK_NB) == 0 else {
      if lock >= 0 { close(lock) }
      throw CommandError("Local server is already running")
    }
    var ready = false
    defer { if !ready { Self.releaseLock(lock) } }
    if lstat(path, &info) == 0, (info.st_mode & S_IFMT) != S_IFSOCK {
      throw CommandError("Unexpected socket path")
    }
    let fd = try Self.publish(path, preparedAt: root + "/control.next", as: &info)
    let limit = DispatchSemaphore(value: 16)
    source = DispatchSource.makeReadSource(
      fileDescriptor: fd, queue: DispatchQueue(label: "HyprIPC.accept"))
    source.setEventHandler {
      let client = accept(fd, nil, nil)
      guard client >= 0 else { return }
      guard limit.wait(timeout: .now()) == .success else {
        close(client)
        return
      }
      DispatchQueue(label: "HyprIPC.client").async {
        defer {
          close(client)
          limit.signal()
        }
        var uid: uid_t = 0
        var gid: gid_t = 0
        guard getpeereid(client, &uid, &gid) == 0, uid == getuid() else { return }
        _ = fcntl(client, F_SETFL, 0)
        LocalSocket.configure(client)
        connection(client)
      }
    }
    let socket = (info.st_dev, info.st_ino)
    stopped.enter()
    source.setCancelHandler { [stopped] in
      close(fd)
      var current = stat()
      if lstat(path, &current) == 0, (current.st_dev, current.st_ino) == socket {
        if unlink(path) == 0, temporary {
          var owned = stat()
          if fstat(lock, &owned) == 0, lstat(lockPath, &current) == 0,
            (current.st_dev, current.st_ino) == (owned.st_dev, owned.st_ino)
          {
            unlink(lockPath)
            rmdir(root)
          }
        }
      }
      Self.releaseLock(lock)
      stopped.leave()
    }
    ready = true
    source.resume()
  }

  /// Clients see the socket only when it is private and accepts them. Until then they find none, or
  /// one that nobody answers, and try again.
  private static func publish(_ path: String, preparedAt draft: String, as info: inout stat) throws
    -> Int32
  {
    unlink(draft)
    let fd = try LocalSocket.open(draft, listening: true)
    guard chmod(draft, 0o600) == 0, listen(fd, 16) == 0, fcntl(fd, F_SETFL, O_NONBLOCK) == 0,
      lstat(draft, &info) == 0, rename(draft, path) == 0
    else {
      close(fd)
      unlink(draft)
      throw CommandError("Cannot listen")
    }
    return fd
  }

  /// A concurrent process launch can briefly retain a duplicate of this descriptor.
  private static func releaseLock(_ lock: Int32) {
    flock(lock, LOCK_UN)
    close(lock)
  }

  /// Release the endpoint and let replies in progress reach their clients, since the process may
  /// end right after. The limit is for a handler that needs the caller's queue.
  package func stop() {
    source.cancel()
    stopped.wait()
    _ = replies.wait(timeout: .now() + 0.5)
  }

  deinit { source.cancel() }
}
