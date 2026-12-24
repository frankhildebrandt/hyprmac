import Foundation
import HyprIPC
import Testing

@testable import HyprMacKit

/// Window moves and scans share the Swift pool with these calls. The two servers together keep
/// more callers waiting than the pool has threads. A blocked pool resumes this test only after the
/// calls have timed out, which takes five seconds.
@Test(.timeLimit(.minutes(1))) func hungAppsLeaveTheSwiftPoolToOtherWork() async throws {
  let session = UUID()
  let apps = [(Endpoint.browser, "browser.status"), (.avatar, "avatar.status")]
  let directories = apps.map { $0.0.directory(session: session) }
  let (arrivals, arrived) = AsyncStream<Void>.makeStream()
  let stall = DispatchGroup()
  stall.enter()
  let servers = try directories.map { directory in
    try LocalServer(directory: directory) { _ in
      arrived.yield()
      stall.wait()
      return nil
    }
  }
  defer {
    for server in servers { server.stop() }
    for directory in directories { try? FileManager.default.removeItem(at: directory) }
  }
  let start = ContinuousClock.now
  let calls = apps.flatMap { _, command in
    (0..<16).map { _ in
      Task { try? await AppBinding.send([command], session: session) {} }
    }
  }
  let waiting = await arrivals.prefix(calls.count).reduce(0) { count, _ in count + 1 }
  await Task.detached {}.value
  let elapsed = start.duration(to: .now)
  stall.leave()
  for call in calls { await call.value }
  #expect(waiting == calls.count)
  #expect(elapsed < .seconds(4))
}
