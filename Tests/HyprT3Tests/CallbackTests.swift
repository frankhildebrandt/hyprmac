import Foundation
import HyprOAuth
import Testing

/// Calls the port like a browser and returns the HTTP status.
private func status(_ address: String, method: String = "GET") async throws -> Int? {
  var request = URLRequest(url: try #require(URL(string: address)))
  request.httpMethod = method
  request.timeoutInterval = 5
  let session = URLSession(configuration: .ephemeral)
  defer { session.invalidateAndCancel() }
  return try await (session.data(for: request).1 as? HTTPURLResponse)?.statusCode
}

@Test(.timeLimit(.minutes(1)))
func aStrayRequestIsRefusedWithoutEndingTheSignIn() async throws {
  let callback = try OAuthCallback(path: "/callback")
  async let result = callback.receive()
  let real = callback.redirect + "?code=real"
  let origin = callback.redirect.replacing("/callback", with: "")
  #expect(try await status(origin + "/favicon.ico") == 404)
  #expect(try await status(real, method: "POST") == 404)
  #expect(try await status(real.replacing("127.0.0.1", with: "localhost")) == 404)
  #expect(try await status(real) == 200)
  #expect(try await result == ["code": "real"])
}

@Test(.timeLimit(.minutes(1)))
func aCallbackWithAnotherStateIsRefusedWithoutEndingTheSignIn() async throws {
  let callback = try OAuthCallback(path: "/callback")
  async let result = callback.receive(state: "mine")
  for forged in ["?code=forged", "?code=forged&state=other", "?error=denied&state="] {
    #expect(try await status(callback.redirect + forged) == 404)
  }
  #expect(try await status(callback.redirect + "?code=real&state=mine") == 200)
  #expect(try await result == ["code": "real", "state": "mine"])
}

@Test(.timeLimit(.minutes(1)))
func anAmbiguousCallbackStillEndsTheSignIn() async throws {
  let callback = try OAuthCallback(path: "/callback")
  let request = Task { try? await status(callback.redirect + "?state=mine&state=other") }
  await #expect(throws: OAuthCallback.Failure.self) { try await callback.receive(state: "mine") }
  _ = await request.value
}
