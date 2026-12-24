import Foundation
import HyprOAuth

package enum ChatFailure: Error, Equatable {
  case signIn, permission, unavailable, limit, storage, unconfirmedRevocation
}

/// Each sign-in gets one loopback port and an independent nonce, state and verifier.
package struct ChatLogin: Sendable {
  static let issuer = "https://auth.openai.com"
  static let resource = "https://api.openai.com/v1"
  static let token = URL(string: issuer + "/api/accounts/oauth/token")!
  static let initial = "dynamic_agent_client"
  static let permission = "chatgpt.tokens.use.direct"
  private let host: String
  private let client: String?
  private let hint: String?
  private let consent: Bool
  private let state = PKCE.random()
  private let proof = PKCE()
  private let callback: OAuthCallback
  let nonce = PKCE.random()

  package init(host: String, client: String? = nil, hint: String? = nil, consent: Bool = false)
    throws
  {
    self.host = host
    self.client = client
    self.hint = hint
    self.consent = consent
    callback = try OAuthCallback(path: "/auth/callback")
  }

  package func authorization() throws -> URL {
    var params = [
      "client_id": client ?? Self.initial,
      "ext_agent_host_id": host, "response_type": "code", "redirect_uri": callback.redirect,
      "scope": "openid profile email offline_access resource.invoke " + Self.permission,
      "resource": Self.resource, "state": state, "nonce": nonce, "code_challenge_method": "S256",
      "code_challenge": proof.challenge,
    ]
    if client == nil {
      params["agent_name_hint"] = "HyprVoice"
    } else {
      params["id_token_hint"] = hint
      if consent { params["prompt"] = "consent" }
    }
    guard let url = URL(string: Self.issuer + "/api/accounts/authorize?" + OAuthForm.query(params))
    else { throw ChatFailure.signIn }
    return url
  }

  package func receive() async throws -> (String, URLRequest) {
    let response = try await callback.receive(state: state)
    let request = try exchange(response)
    guard let issued = response["client_id"] ?? client else { throw ChatFailure.signIn }
    return (issued, request)
  }

  package func exchange(_ result: [String: String]) throws -> URLRequest {
    guard result["state"] == state, result["error"] == nil,
      result["iss"].map({ $0 == Self.issuer }) ?? true,
      let issued = result["client_id"] ?? client, !issued.isEmpty, issued != Self.initial,
      client == nil || issued == client, issued.utf8.count <= 512,
      issued.utf8.allSatisfy({ (33...126).contains($0) }),
      let code = result["code"], !code.isEmpty
    else { throw ChatFailure.signIn }
    return OAuthForm.request(
      Self.token,
      [
        "grant_type": "authorization_code", "code": code, "client_id": issued,
        "code_verifier": proof.verifier, "redirect_uri": callback.redirect,
        "resource": Self.resource,
      ])
  }
}
