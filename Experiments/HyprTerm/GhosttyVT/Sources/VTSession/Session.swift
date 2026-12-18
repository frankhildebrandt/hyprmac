import Foundation

public final class Session {
  private let server = Process()
  private let lifetime = Pipe()
  private let events = Pipe()
  public let path: String

  public init(binary: URL) throws {
    let directory = "/private/tmp/vt-\(UUID().uuidString)"
    try checked(mkdir(directory, 0o700))
    path = directory + "/pty"
    server.executableURL = binary
    server.arguments = ["serve", path]
    server.standardInput = lifetime
    server.standardOutput = events
    try server.run()
    guard try events.fileHandleForReading.read(upToCount: 1) == Data([1]) else {
      throw Failure.closed
    }
  }

  deinit {
    try? lifetime.fileHandleForWriting.close()
    if server.isRunning { server.waitUntilExit() }
    unlink(path)
    rmdir((path as NSString).deletingLastPathComponent)
  }

  public func attach() throws -> Client { try Client(path: path) }

  package var pid: pid_t { server.processIdentifier }

  public func waitForDetach() throws {
    guard try events.fileHandleForReading.read(upToCount: 1) == Data([2]) else {
      throw Failure.closed
    }
  }

  public func wait() -> Int32 {
    server.waitUntilExit()
    return server.terminationStatus
  }
}
