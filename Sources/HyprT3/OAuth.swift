import CryptoKit
import Foundation

struct OAuth: Sendable {
  let endpoint: URL
  let http: HTTP
  private var issuer: String { String(endpoint.absoluteString.dropLast(4)) }

  struct Grant: Sendable {
    let token: String
    let writable: Bool
    let revocationURL: URL

    func revoke() async {
      let request = OAuth.form(revocationURL, ["token": token])
      _ = try? await OAuth.finishTokenRequest(request)
    }
  }

  /// T3 hosts discovery and all authorization endpoints on the configured MCP origin.
  func login(open: T3MCPClient.OpenBrowser) async throws -> Grant {
    let resource = try await metadata("/.well-known/oauth-protected-resource/mcp")
    guard resource["resource"] as? String == endpoint.absoluteString,
      resource["authorization_servers"] as? [String] == [issuer]
    else { throw T3Error.authorizationFailed }
    let metadata = try await metadata("/.well-known/oauth-authorization-server")
    guard metadata["issuer"] as? String == issuer,
      (metadata["code_challenge_methods_supported"] as? [String])?.contains("S256") == true,
      metadata["registration_endpoint"] as? String == issuer + "/oauth/mcp/register",
      metadata["authorization_endpoint"] as? String == issuer + "/oauth/mcp/authorize",
      metadata["revocation_endpoint"] as? String == issuer + "/oauth/mcp/revoke",
      metadata["token_endpoint"] as? String == issuer + "/oauth/mcp/token"
    else { throw T3Error.authorizationFailed }

    let callback = try OAuthCallback()
    let registration = try URLRequest.post(
      url("/oauth/mcp/register"),
      json: [
        "client_name": "HyprBrowser", "redirect_uris": [callback.redirect],
        "token_endpoint_auth_method": "none", "response_types": ["code"],
        "grant_types": ["authorization_code"],
      ])
    let client = try await http.request(registration).0.object()
    guard let id = client["client_id"] as? String, !id.isEmpty,
      client["redirect_uris"] as? [String] == [callback.redirect]
    else { throw T3Error.authorizationFailed }

    let verifier = Self.random()
    let state = Self.random()
    let common = [
      "client_id": id, "redirect_uri": callback.redirect, "resource": endpoint.absoluteString,
    ]
    var authorization = URLComponents(string: issuer + "/oauth/mcp/authorize")
    authorization?.queryItems = common.merging([
      "response_type": "code", "state": state, "code_challenge_method": "S256",
      "code_challenge": Self.base64URL(Data(SHA256.hash(data: Data(verifier.utf8)))),
    ]) { old, _ in old }.map(URLQueryItem.init)
    guard let target = authorization?.url else { throw T3Error.authorizationFailed }
    try await MainActor.run {
      try Task.checkCancellation()
      guard open(target) else { throw T3Error.authorizationFailed }
    }
    let code = try await callback.code(state: state, issuer: issuer)
    let request = try Self.form(
      url("/oauth/mcp/token"),
      common.merging([
        "grant_type": "authorization_code", "code": code, "code_verifier": verifier,
      ]) { old, _ in old })
    try Task.checkCancellation()
    let result = try await Self.finishTokenRequest(request).object()
    guard let token = result["access_token"] as? String, !token.isEmpty,
      token.utf8.allSatisfy({ (33...126).contains($0) })
    else { throw T3Error.authorizationFailed }
    let scopes = (result["scope"] as? String)?.split(separator: " ") ?? []
    let grant = try Grant(
      token: token, writable: scopes.contains("orchestration:operate"),
      revocationURL: url("/oauth/mcp/revoke"))
    guard result["token_type"] as? String == "Bearer", scopes.contains("orchestration:read") else {
      await grant.revoke()
      throw T3Error.authorizationFailed
    }
    return grant
  }

  /// Give an initiated exchange or revocation a bounded chance to finish after cancellation.
  private static func finishTokenRequest(_ request: URLRequest) async throws -> Data {
    try await Task {
      let transport = HTTP(resourceTimeout: 3)
      defer { transport.cancel() }
      return try await transport.request(request).0
    }.value
  }

  private func metadata(_ path: String) async throws -> [String: Any] {
    try await http.request(URLRequest(url: url(path))).0.object()
  }

  private func url(_ path: String) throws -> URL {
    guard let url = URL(string: issuer + path) else { throw T3Error.invalidEndpoint }
    return url
  }

  private static func form(_ url: URL, _ fields: [String: String]) -> URLRequest {
    var request = URLRequest(url: url)
    request.httpMethod = "POST"
    request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
    var parts = URLComponents()
    parts.queryItems = fields.map(URLQueryItem.init)
    request.httpBody = parts.percentEncodedQuery?.replacingOccurrences(of: "+", with: "%2B").data(
      using: .utf8)
    return request
  }

  private static func random() -> String {
    SymmetricKey(size: .bits256).withUnsafeBytes { base64URL(Data($0)) }
  }

  private static func base64URL(_ data: Data) -> String {
    data.base64EncodedString().replacingOccurrences(of: "+", with: "-")
      .replacingOccurrences(of: "/", with: "_").replacingOccurrences(of: "=", with: "")
  }
}
