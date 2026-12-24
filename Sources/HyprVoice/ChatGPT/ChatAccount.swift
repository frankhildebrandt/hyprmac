import Foundation

package struct ChatAccount: Codable, Identifiable, Sendable {
  package let id: String
  package let identity: ChatIdentity
  var grant: Grant?
  package var label: String { (identity.email ?? "ChatGPT") + " · " + id.suffix(8) }

  package var canUsePlan: Bool { planAccess != nil }

  /// The access token, only with the permission to use the ChatGPT plan.
  var planAccess: String? {
    grant?.permissions.contains(ChatLogin.permission) == true ? grant?.access : nil
  }

  struct Grant: Codable, Sendable {
    let identityToken: String
    let access: String?
    let refresh: String?
    let expires: Date
    let permissions: Set<String>
  }
}

struct ChatTokens: Decodable {
  let accessToken, refreshToken, idToken, scope, tokenType: String?
  let expiresIn: TimeInterval?

  func grant(previous: ChatAccount.Grant? = nil) throws -> ChatAccount.Grant {
    let permissions =
      scope.map { Set($0.split(separator: " ").map(String.init)) }
      ?? previous?.permissions ?? []
    guard let id = previous?.identityToken ?? idToken else { throw ChatFailure.signIn }
    if permissions.contains(ChatLogin.permission) {
      guard let token = accessToken, !token.isEmpty,
        token.utf8.allSatisfy({ (33...126).contains($0) }),
        tokenType?.lowercased() == "bearer", let lifetime = expiresIn, lifetime > 0
      else { throw ChatFailure.signIn }
    }
    return .init(
      identityToken: id, access: accessToken, refresh: refreshToken,
      expires: Date().addingTimeInterval(expiresIn ?? 0), permissions: permissions)
  }
}
