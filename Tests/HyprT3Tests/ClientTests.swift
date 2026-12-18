import Foundation
import HyprT3
import Testing

@Test func opaqueThreadIdentitySurvivesPersistence() throws {
  let id = T3ThreadID(environmentID: "a:b%3A", threadID: "c:%")
  let data = try JSONEncoder().encode(id)
  #expect(try JSONDecoder().decode(T3ThreadID.self, from: data) == id)
  #expect(id != T3ThreadID(environmentID: "a", threadID: "b%3A:c:%"))
}

@Test(arguments: [
  "http://example.org/mcp", "http://localhost.evil.org/mcp", "https://a:b@example.org/mcp",
  "https://example.org/mcp?token=x", "https://example.org/mcp#fragment", "https://example.org/",
])
func rejectsUnsafeEndpoints(_ address: String) throws {
  let endpoint = try #require(URL(string: address))
  #expect(throws: T3Error.invalidEndpoint) {
    _ = try T3MCPClient(endpoint: endpoint, profileID: UUID()) { _ in false }
  }
}

@Test func connectHonorsReadOnlyGrantDespiteAdvertisedWrites() async throws {
  let fixture = try await Fixture()
  let client = try fixture.client()
  let capabilities = try await client.connect()
  #expect(capabilities == T3Capabilities(canSend: false, canLaunch: false))
  #expect(fixture.calls.withLock { $0 } == ["initialize", "notifications/initialized", "tools/list"])
}
