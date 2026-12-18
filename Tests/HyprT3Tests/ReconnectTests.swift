import HyprT3
import Testing

private func suspendedClient(_ fixture: Fixture) async throws -> T3MCPClient {
  let client = try fixture.client()
  _ = try await client.connect()
  await #expect(throws: T3Error.disconnected) { _ = try await client.projects(cursor: nil) }
  try #require(await client.canResume)
  return client
}

@Test func transientReconnectFailureRetainsTheOriginalAuthorization() async throws {
  let fixture = try await Fixture(failure: .resumeUnavailable)
  let client = try await suspendedClient(fixture)
  await #expect(throws: T3Error.unavailable) { _ = try await client.connect() }
  #expect(await client.canResume)
  _ = try await client.connect()
  #expect(await !client.canResume)
  #expect(fixture.issued.withLock { $0 } == 1)
  #expect(fixture.revoked.withLock { $0.isEmpty })
  #expect(fixture.calls.withLock { $0.filter { $0 == "tools/call" }.count } == 1)
  await client.disconnect()
  #expect(fixture.revoked.withLock { $0 } == ["fixture-1"])
}

@Test(arguments: [true, false])
func onlyExplicitLogoutRevokesDuringReconnect(disconnect: Bool) async throws {
  let fixture = try await Fixture(failure: .pauseResume)
  let client = try await suspendedClient(fixture)
  let attempt = Task { try await client.connect() }
  defer { attempt.cancel() }
  try await fixture.waitForCall("resuming")
  if disconnect {
    await client.disconnect()
  } else {
    attempt.cancel()
  }
  await #expect(throws: CancellationError.self) { _ = try await attempt.value }
  #expect(await client.canResume == !disconnect)
  #expect(fixture.revoked.withLock { $0 } == (disconnect ? ["fixture-1"] : []))
  _ = try await client.connect()
  #expect(fixture.issued.withLock { $0 } == (disconnect ? 2 : 1))
}

@Test func invalidAuthorizationIsDiscardedOnReconnect() async throws {
  let fixture = try await Fixture(failure: .resumeUnauthorized)
  let client = try await suspendedClient(fixture)
  await #expect(throws: T3Error.disconnected) { _ = try await client.connect() }
  #expect(await !client.canResume)
  _ = try await client.connect()
  #expect(fixture.issued.withLock { $0 } == 2)
  await client.disconnect()
  #expect(fixture.revoked.withLock { $0 } == ["fixture-2"])
}
