import Testing

/// Poll until the condition holds. Other suites can occupy the main actor for seconds.
func waitUntil(
  isolation: isolated (any Actor)? = #isolation, _ ready: () async throws -> Bool
) async throws {
  let deadline = ContinuousClock.now + .seconds(15)
  while try await !ready() {
    try #require(ContinuousClock.now < deadline)
    try await Task.sleep(for: .milliseconds(5))
  }
}
