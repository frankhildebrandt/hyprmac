import Darwin
import Foundation

package final class LocalServer {
  private let source: DispatchSourceRead

  /// Each connection gets its own queue so blocked callers on the global pool cannot starve replies.
  package init(directory: URL, handler: @escaping @Sendable (String) -> String?) throws {
    let root = directory.path
    if mkdir(root, 0o700) != 0 && errno != EEXIST {
      throw CommandError("Cannot create runtime directory")
    }
    var info = stat()
    guard lstat(root, &info) == 0, info.st_uid == getuid(), (info.st_mode & S_IFMT) == S_IFDIR,
      info.st_mode & 0o077 == 0
    else { throw CommandError("Expected private directory with mode 0700") }
    let path = directory.appendingPathComponent("control.sock").path
    let lock = Darwin.open(root + "/server.lock", O_CREAT | O_RDWR | O_CLOEXEC | O_NOFOLLOW, 0o600)
    guard lock >= 0, flock(lock, LOCK_EX | LOCK_NB) == 0 else {
      if lock >= 0 { close(lock) }
      throw CommandError("Local server is already running")
    }
    var ready = false
    defer { if !ready { close(lock) } }
    if lstat(path, &info) == 0 {
      guard (info.st_mode & S_IFMT) == S_IFSOCK else {
        throw CommandError("Unexpected socket path")
      }
      unlink(path)
    }
    let fd = try LocalSocket.open(path, listening: true)
    guard chmod(path, 0o600) == 0, listen(fd, 16) == 0, fcntl(fd, F_SETFL, O_NONBLOCK) == 0 else {
      close(fd)
      throw CommandError("Cannot listen")
    }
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
        if let line = try? LocalSocket.readLine(client), let response = handler(line) {
          try? LocalSocket.send(response, to: client)
        }
      }
    }
    source.setCancelHandler {
      close(fd)
      unlink(path)
      close(lock)
    }
    ready = true
    source.resume()
  }

  package func stop() { source.cancel() }
  deinit { source.cancel() }
}
