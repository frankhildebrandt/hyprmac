import Foundation
import HyprOAuth

extension ChatService {
  private struct Metadata: Decodable {
    let issuer, jwksUri, revocationEndpoint: String
  }

  private func metadata() async throws -> Metadata {
    let endpoint = URL(string: ChatLogin.issuer + "/.well-known/openid-configuration")!
    let response = try await send(URLRequest(url: endpoint))
    try response.requireSuccess()
    let info = try Self.decoder.decode(Metadata.self, from: response.data)
    guard info.issuer == ChatLogin.issuer, info.jwksUri == info.issuer + "/.well-known/jwks.json",
      info.revocationEndpoint == info.issuer + "/api/accounts/oauth/revoke"
    else { throw ChatFailure.signIn }
    return info
  }

  package func authenticate(
    host: String, prior: ChatAccount?, open: @MainActor (URL) -> Bool
  ) async throws -> ChatAccount {
    let login = try ChatLogin(
      host: host, client: prior?.id, hint: prior?.grant?.identityToken,
      consent: prior?.grant != nil && prior?.canUsePlan == false)
    try Task.checkCancellation()
    guard try open(login.authorization()) else { throw ChatFailure.signIn }
    let (client, exchange) = try await login.receive()
    let info = try await metadata()
    let keys = try await send(URLRequest(url: URL(string: info.jwksUri)!))
    try keys.requireSuccess()
    try Task.checkCancellation()
    let response = try await Task { try await send(exchange) }.value
    guard response.status == 200 else { throw ChatFailure.signIn }
    let tokens = try Self.decoder.decode(ChatTokens.self, from: response.data)
    do {
      try Task.checkCancellation()
      let grant = try tokens.grant()
      let identity = try ChatIdentity.validate(
        grant.identityToken, jwks: keys.data, client: client, nonce: login.nonce)
      guard prior == nil || prior?.identity.subject == identity.subject else {
        throw ChatFailure.signIn
      }
      return ChatAccount(id: client, identity: identity, grant: grant)
    } catch {
      _ = await Task { await revoke(tokens.refreshToken, client: client) }.value
      throw error
    }
  }

  func revoke(_ token: String?, client: String) async -> Bool {
    guard let token, !token.isEmpty else { return true }
    for attempt in 0...1 {
      if attempt > 0 { try? await Task.sleep(for: .milliseconds(350)) }
      do {
        let endpoint = try await metadata().revocationEndpoint
        let request = OAuthForm.request(
          URL(string: endpoint)!,
          [
            "token": token, "token_type_hint": "refresh_token", "client_id": client,
          ])
        let result = try await send(request)
        if result.status == 200 { return true }
        if result.status < 500 { return false }
      } catch { continue }
    }
    return false
  }
}
