import Foundation
import Synchronization
import Testing

@testable import HyprIPC

/// A client that sees a socket others could open treats the server as untrusted and gives up, even
/// if the app is only starting.
@Test func aStartingServerNeverShowsASocketThatOthersCouldOpen() throws {
  let directory = URL(filePath: "/private/tmp/" + UUID().uuidString)
  let path = directory.appending(path: "control.sock").path
  defer { try? FileManager.default.removeItem(at: directory) }
  let modes = Mutex<Set<mode_t>>([])
  let started = Atomic(false)
  let watching = DispatchSemaphore(value: 0)
  let watcher = DispatchGroup()
  DispatchQueue(label: "test.watcher").async(group: watcher) {
    watching.signal()
    while !started.load(ordering: .relaxed) {
      var info = stat()
      if lstat(path, &info) == 0 { modes.withLock { _ = $0.insert(info.st_mode & 0o777) } }
    }
  }
  watching.wait()
  do {
    defer {
      started.store(true, ordering: .relaxed)
      watcher.wait()
    }
    for _ in 0..<500 {
      let server = try LocalServer(directory: directory) { _ in nil }
      server.stop()
    }
  }
  let seen = modes.withLock { $0 }
  #expect(seen == [0o600])
}
