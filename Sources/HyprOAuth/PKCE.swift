import CryptoKit
import Foundation

package struct PKCE: Sendable {
  package let verifier = random()
  package init() {}
  package var challenge: String { Self.base64URL(Data(SHA256.hash(data: Data(verifier.utf8)))) }

  package static func random() -> String {
    SymmetricKey(size: .bits256).withUnsafeBytes { base64URL(Data($0)) }
  }

  private static func base64URL(_ data: Data) -> String {
    data.base64EncodedString().replacingOccurrences(of: "+", with: "-")
      .replacingOccurrences(of: "/", with: "_").replacingOccurrences(of: "=", with: "")
  }
}

package enum OAuthForm {
  package static func query(_ fields: [String: String]) -> String {
    var parts = URLComponents()
    parts.queryItems = fields.map(URLQueryItem.init)
    return (parts.percentEncodedQuery ?? "").replacingOccurrences(of: "+", with: "%2B")
  }
  package static func request(_ url: URL, _ fields: [String: String]) -> URLRequest {
    var request = URLRequest(url: url)
    request.httpMethod = "POST"
    request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
    request.httpBody = Data(query(fields).utf8)
    return request
  }
}
