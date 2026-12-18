import Foundation
import HyprT3
import Testing

@Test func disconnectRevokesOnlyItsOwnProfile() async throws {
  let first = try await Fixture()
  let other = try await Fixture()
  let a = try first.client()
  let b = try other.client()
  _ = try await a.connect()
  _ = try await b.connect()
  await a.disconnect()
  #expect(first.calls.withLock { $0.last } == "revoke")
  #expect(!other.calls.withLock { $0.contains("revoke") })
  await #expect(throws: T3Error.disconnected) { _ = try await a.projects(cursor: nil) }
}

@Test func anExpiredMCPSessionRequiresExplicitReconnection() async throws {
  let fixture = try await Fixture(failure: .expired)
  let client = try fixture.client()
  _ = try await client.connect()
  await #expect(throws: T3Error.disconnected) { _ = try await client.projects(cursor: nil) }
  await #expect(throws: T3Error.disconnected) { _ = try await client.projects(cursor: nil) }
  #expect(fixture.calls.withLock { $0.filter { $0 == "tools/call" }.count } == 1)
}

@Test(arguments: [Fixture.Failure.wrongState, .wrongIssuer])
func rejectsUnboundAuthorizationResponse(_ failure: Fixture.Failure) async throws {
  let fixture = try await Fixture(failure: failure)
  let client = try fixture.client()
  await #expect(throws: T3Error.authorizationFailed) { _ = try await client.connect() }
  #expect(fixture.calls.withLock { $0.isEmpty })
}

@Test func disconnectCancelsAnOngoingLogin() async throws {
  let fixture = try await Fixture(failure: .pausedLogin)
  let client = try fixture.client()
  let task = Task { try await client.connect() }
  defer { task.cancel() }
  for _ in 0..<200 {
    if fixture.calls.withLock({ $0.contains("open") }) { break }
    try await Task.sleep(for: .milliseconds(10))
  }
  try #require(fixture.calls.withLock { $0.contains("open") })
  await client.disconnect()
  await #expect(throws: CancellationError.self) { _ = try await task.value }
}

@Test func missingToolDisablesLaunchIndependently() async throws {
  let fixture = try await Fixture(write: true, failure: .missingLaunch)
  let client = try fixture.client()
  let permissions = try await client.connect()
  #expect(permissions == T3Capabilities(canSend: true, canLaunch: false))
}

@Test(arguments: [Fixture.Failure.redirect, .lostReply])
func failedWritesAreNeitherFollowedNorRetried(_ failure: Fixture.Failure) async throws {
  let fixture = try await Fixture(write: true, failure: failure)
  let client = try fixture.client()
  _ = try await client.connect()
  await #expect(throws: T3Error.self) {
    _ = try await client.launch("Hi", in: .init(environmentID: nil, projectID: "p"))
  }
  #expect(fixture.calls.withLock { $0.filter { $0 == "tools/call" }.count } == 1)
}

@Test func rejectsIncompleteTextWithoutValidContinuation() async throws {
  let fixture = try await Fixture { _, _ in
    let item: Object = [
      "position": 1, "itemId": "i", "type": "assistant_message", "text": "part",
      "textTruncated": true,
    ]
    let thread = ["threadId": "t", "title": "Test", "status": "running"]
    return ["structuredContent": ["thread": thread, "items": [item]]]
  }
  let client = try fixture.client()
  _ = try await client.connect()
  await #expect(throws: T3Error.invalidResponse) {
    _ = try await client.read(.init(environmentID: nil, threadID: "t"), before: nil)
  }
}
