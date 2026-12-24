import Foundation
import HyprIPC
import Testing

@testable import HyprMacKit

/// Window moves and scans share the Swift pool with these calls. The two servers together keep
/// more callers waiting than the pool has threads.
@Test func hungAppsLeaveTheSwiftPoolToOtherWork() async throws {
  let session = UUID()
  let stall = DispatchGroup()
  stall.enter()
  let directories = [Endpoint.browser, .avatar].map { $0.directory(session: session) }
  let servers = try directories.map { directory in
    try LocalServer(directory: directory) { _ in
      stall.wait()
      return nil
    }
  }
  defer {
    stall.leave()
    for server in servers { server.stop() }
    for directory in directories { try? FileManager.default.removeItem(at: directory) }
  }
  let start = ContinuousClock.now
  for command in ["browser.status", "avatar.status"] {
    for _ in 0..<16 {
      Task { try? await AppBinding.send([command], session: session) {} }
    }
  }
  try await Task.sleep(for: .milliseconds(200))
  await Task.detached {}.value
  #expect(start.duration(to: .now) < .seconds(2))
}
