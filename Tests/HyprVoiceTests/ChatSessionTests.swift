import Foundation
import HyprVoice
import Testing

@MainActor final class ChatFixture {
  let signer: TestIssuer
  var authorize = [[String: String]]()
  var body = [[String: String]]()
  var paths = [String]()
  var client = "registered"
  var subject = "person"
  var scope = "openid email offline_access chatgpt.tokens.use.direct"
  var expires = 3600
  var issuer = "https://auth.openai.com"
  var modelStatus = 200
  var models = testModels
  var status = 200
  var reply: Task<Void, Never>?
  init() throws { signer = try TestIssuer() }

  private func items(_ string: String) -> [String: String] {
    URLComponents(string: string)?.queryItems?.reduce(into: [:]) { $0[$1.name] = $1.value } ?? [:]
  }

  func open(_ url: URL) -> Bool {
    let params = items(url.absoluteString)
    authorize.append(params)
    guard let redirect = params["redirect_uri"], redirect.hasPrefix("http://127.0.0.1:"),
      let state = params["state"],
      let callback = URL(string: redirect + "?code=example&client_id=" + client + "&state=" + state)
    else { return false }
    reply = Task {
      let session = URLSession(configuration: .ephemeral)
      defer { session.invalidateAndCancel() }
      _ = try? await session.data(from: callback)
    }
    return true
  }

  func send(_ request: URLRequest) async throws -> ChatResponse {
    let url = try #require(request.url)
    paths.append(url.path)
    let form = items("?" + String(decoding: request.httpBody ?? Data(), as: UTF8.self))
    if request.httpMethod == "POST" { body.append(form) }
    switch url.path {
    case "/.well-known/openid-configuration":
      return try json([
        "issuer": issuer, "jwks_uri": issuer + "/.well-known/jwks.json",
        "revocation_endpoint": issuer + "/api/accounts/oauth/revoke",
      ])
    case "/.well-known/jwks.json": return ChatResponse(signer.keys)
    case "/api/accounts/oauth/token":
      if form["grant_type"] == "refresh_token" {
        return try json([
          "access_token": "new-access", "refresh_token": "new-refresh",
          "token_type": "Bearer", "expires_in": 3600,
        ])
      }
      let nonce = try #require(authorize.last?["nonce"])
      return try json([
        "id_token": signer.token(nonce: nonce, client: client, subject: subject),
        "token_type": "Bearer", "access_token": "sample", "refresh_token": "refresh",
        "scope": scope, "expires_in": expires,
      ])
    case "/api/accounts/oauth/revoke": return ChatResponse(Data(), status: status)
    case "/v1/models": return ChatResponse(models, status: modelStatus)
    case "/v1/responses": return ChatResponse(Data(testEvents.utf8), status: status)
    default: throw ChatFailure.unavailable
    }
  }

  private func json(_ data: [String: Any]) throws -> ChatResponse {
    ChatResponse(try JSONSerialization.data(withJSONObject: data))
  }
}

@Test(.timeLimit(.minutes(1))) @MainActor
func signInPreservesIdentityWithoutTreatingIdentityAsInferencePermission() async throws {
  let mock = try ChatFixture()
  let service = ChatService(send: mock.send)
  mock.scope = "openid email"
  let account = try await service.authenticate(host: "host", prior: nil, open: mock.open)
  #expect(account.id == "registered")
  #expect(account.identity.subject == "person")
  #expect(!account.canUsePlan)
  #expect(!mock.paths.contains("/v1/models"))
  mock.scope = "openid chatgpt.tokens.use.direct"
  let connected = try await service.authenticate(host: "host", prior: account, open: mock.open)
  #expect(connected.canUsePlan)
  #expect(mock.authorize.last?["prompt"] == "consent")
  #expect(mock.authorize.last?["client_id"] == "registered")
  mock.subject = "another"
  await #expect(throws: ChatFailure.signIn) {
    try await service.authenticate(host: "host", prior: connected, open: mock.open)
  }
  #expect(mock.paths.last == "/api/accounts/oauth/revoke")
  mock.issuer = "https://other.invalid"
  await #expect(throws: ChatFailure.signIn) {
    try await service.authenticate(host: "host", prior: nil, open: mock.open)
  }
}
