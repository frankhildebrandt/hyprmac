import HyprT3
import Testing

@Test(arguments: [Fixture.Failure.wrongTokenType, .insufficientScope])
func unusableTokenIsRevokedWithoutStartingMCP(_ failure: Fixture.Failure) async throws {
  let fixture = try await Fixture(failure: failure)
  let client = try fixture.client()
  await #expect(throws: T3Error.authorizationFailed) { _ = try await client.connect() }
  await client.disconnect()
  #expect(fixture.revoked.withLock { $0 } == ["fixture-1"])
  #expect(fixture.calls.withLock { $0 } == ["revoke"])
}

@Test(arguments: [true, false])
func interruptedTokenExchangeStillRevokesTheIncomingToken(disconnect: Bool) async throws {
  let fixture = try await Fixture(failure: .delayToken)
  let client = try fixture.client()
  let login = Task { try await client.connect() }
  defer { login.cancel() }
  try await fixture.waitForCall("issuing")
  if disconnect {
    await client.disconnect()
  } else {
    login.cancel()
  }
  await #expect(throws: CancellationError.self) { _ = try await login.value }
  #expect(fixture.issued.withLock { $0 } == 1)
  #expect(fixture.revoked.withLock { $0 } == ["fixture-1"])
  #expect(fixture.calls.withLock { $0 } == ["issuing", "revoke"])
  #expect(await !client.canResume)
}

@Test func cancellationOfAnUnansweredExchangeIsBounded() async throws {
  let fixture = try await Fixture(failure: .lostToken)
  let client = try fixture.client()
  let login = Task { try await client.connect() }
  defer { login.cancel() }
  try await fixture.waitForCall("issuing")
  let started = ContinuousClock.now
  login.cancel()
  await #expect(throws: CancellationError.self) { _ = try await login.value }
  #expect(started.duration(to: .now) < .seconds(8))
  #expect(fixture.calls.withLock { $0 } == ["issuing"])
}
