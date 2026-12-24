import CryptoKit
import Foundation
import HyprVoice
import Testing

private func query(_ value: String) throws -> [String: String] {
  let fields = try #require(URLComponents(string: value)?.queryItems)
  return fields.reduce(into: [:]) { $0[$1.name] = $1.value }
}

@Test func newChatRegistrationBindsTheIssuedClientToItsOwnLoopbackAndVerifier() throws {
  let host = "urn:uuid:" + UUID().uuidString.lowercased()
  let login = try ChatLogin(host: host)
  let url = try login.authorization()
  let fields = try query(url.absoluteString)
  #expect(url.absoluteString.hasPrefix("https://auth.openai.com/api/accounts/authorize?"))
  #expect(fields["client_id"] == "dynamic_agent_client")
  #expect(fields["agent_name_hint"] == "HyprVoice")
  #expect(fields["ext_agent_host_id"] == host)
  #expect(fields["resource"] == "https://api.openai.com/v1")
  #expect(fields["code_challenge_method"] == "S256")
  #expect(
    fields["scope"]
      == "openid profile email offline_access resource.invoke chatgpt.tokens.use.direct")
  let redirect = try #require(fields["redirect_uri"])
  #expect(redirect.hasPrefix("http://127.0.0.1:"))
  #expect(redirect.hasSuffix("/auth/callback"))
  let state = try #require(fields["state"])
  #expect(state.count >= 32 && fields["nonce"] != state)
  let fresh = try query(ChatLogin(host: host).authorization().absoluteString)
  for key in ["state", "nonce", "code_challenge"] { #expect(fresh[key] != fields[key]) }
  let grant = try login.exchange(["state": state, "code": "code+1", "client_id": "issued"]).request
  #expect(grant.url?.absoluteString == "https://auth.openai.com/api/accounts/oauth/token")
  #expect(grant.httpMethod == "POST")
  let body = try query("?" + String(decoding: try #require(grant.httpBody), as: UTF8.self))
  #expect(body["redirect_uri"] == redirect)
  #expect(body["client_id"] == "issued")
  #expect(body["code"] == "code+1")
  #expect(body["grant_type"] == "authorization_code")
  #expect(body["resource"] == fields["resource"])
  let proof = try #require(body["code_verifier"])
  let challenge = Data(SHA256.hash(data: Data(proof.utf8))).base64EncodedString()
    .replacingOccurrences(of: "+", with: "-").replacingOccurrences(of: "/", with: "_")
    .replacingOccurrences(of: "=", with: "")
  #expect(fields["code_challenge"] == challenge)
  #expect(body["client_secret"] == nil)
}

@Test func aReturningRegistrationNeverAcceptsAnotherClientOrADeclinedGrant() throws {
  let login = try ChatLogin(host: "host", client: "registered", hint: "stored.id")
  let fields = try query(login.authorization().absoluteString)
  #expect(fields["agent_name_hint"] == nil)
  #expect(fields["client_id"] == "registered")
  #expect(fields["id_token_hint"] == "stored.id")
  #expect(fields["prompt"] == nil)
  let state = try #require(fields["state"])
  let expected = ["code": "one", "state": state]
  let exchange = try login.exchange(expected).request
  let body = try query("?" + String(decoding: try #require(exchange.httpBody), as: UTF8.self))
  #expect(body["client_id"] == "registered")
  for extra in [
    ["client_id": "someone-else"], ["state": "wrong"], ["code": ""],
    ["iss": "https://other.invalid"], ["error": "access_denied"],
  ] {
    #expect(throws: ChatFailure.signIn) {
      try login.exchange(expected.merging(extra) { _, new in new })
    }
  }
  let retry = try ChatLogin(host: "host", client: "registered", consent: true)
  #expect(try query(retry.authorization().absoluteString)["prompt"] == "consent")
}

@Test(.timeLimit(.minutes(1)), arguments: [false, true])
func theLoopbackAcceptsOnlyAnUnambiguousRegistration(duplicate: Bool) async throws {
  let login = try ChatLogin(host: "host")
  let fields = try query(login.authorization().absoluteString)
  let callback = try #require(fields["redirect_uri"])
  let state = try #require(fields["state"])
  let extra = duplicate ? "&state=malformed" : ""
  let url = try #require(
    URL(string: callback + "?code=received&client_id=client&state=" + state + extra))
  let session = URLSession(configuration: .ephemeral)
  defer { session.invalidateAndCancel() }
  let delivery = Task { try? await session.data(from: url) }
  if duplicate {
    await #expect(throws: (any Error).self) { try await login.receive() }
  } else {
    let (client, grant) = try await login.receive()
    #expect(client == "client")
    #expect(
      try query("?" + String(decoding: try #require(grant.httpBody), as: UTF8.self))["code"]
        == "received")
  }
  delivery.cancel()
  _ = await delivery.value
}

@Test(.timeLimit(.minutes(1))) func aForgedCallbackCannotEndTheSignIn() async throws {
  let login = try ChatLogin(host: "host")
  let fields = try query(login.authorization().absoluteString)
  let callback = try #require(fields["redirect_uri"]) + "?client_id=client"
  let state = try #require(fields["state"])
  let forged = try #require(URL(string: callback + "&code=forged&state=other"))
  let real = try #require(URL(string: callback + "&code=real&state=" + state))
  let session = URLSession(configuration: .ephemeral)
  defer { session.invalidateAndCancel() }
  let delivery = Task {
    _ = try? await session.data(from: forged)
    _ = try? await session.data(from: real)
  }
  defer { delivery.cancel() }
  let (_, grant) = try await login.receive()
  let sent = try #require(grant.httpBody)
  #expect(try query("?" + String(decoding: sent, as: UTF8.self))["code"] == "real")
}
