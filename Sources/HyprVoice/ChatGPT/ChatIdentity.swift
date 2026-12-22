import Foundation
import Security

package struct ChatIdentity: Codable, Equatable, Sendable {
  package let subject: String
  package let email: String?

  private struct Header: Decodable { let kid, alg: String }
  private struct Claims: Decodable {
    let iss, sub, nonce: String
    let email, azp: String?
    let exp: TimeInterval
    let nbf: TimeInterval?
  }
  private struct Audience: Decodable { let aud: String }
  private struct Audiences: Decodable { let aud: [String] }
  private struct Keys: Decodable { let keys: [SigningKey] }

  /// Restrict verification to the OpenAI issuer and its advertised RS256 signing keys.
  package static func validate(_ token: String, jwks: Data, client: String, nonce: String) throws
    -> Self
  {
    let parts = token.split(separator: ".", omittingEmptySubsequences: false)
    let decoder = JSONDecoder()
    guard parts.count == 3,
      let header = try? decoder.decode(Header.self, from: Data(url64: parts[0])),
      header.alg == "RS256", !header.kid.isEmpty,
      let key = try decoder.decode(Keys.self, from: jwks).keys.first(where: { $0.kid == header.kid }
      ),
      SecKeyVerifySignature(
        try key.publicKey(), .rsaSignatureMessagePKCS1v15SHA256,
        Data(parts.prefix(2).joined(separator: ".").utf8) as CFData,
        try Data(url64: parts[2]) as CFData, nil)
    else { throw ChatFailure.signIn }

    let payload = try Data(url64: parts[1])
    let claims = try decoder.decode(Claims.self, from: payload)
    let now = Date().timeIntervalSince1970
    let audiences: [String]
    if let single = try? decoder.decode(Audience.self, from: payload) {
      audiences = [single.aud]
    } else {
      audiences = try decoder.decode(Audiences.self, from: payload).aud
    }
    guard claims.iss == ChatLogin.issuer, claims.exp > now, claims.nbf ?? 0 <= now,
      claims.nonce == nonce, !claims.sub.isEmpty, audiences.contains(client),
      claims.azp == client || (claims.azp == nil && audiences.count == 1)
    else { throw ChatFailure.signIn }
    return ChatIdentity(subject: claims.sub, email: claims.email)
  }
}

extension Data {
  fileprivate init(url64: some StringProtocol) throws {
    let value = String(url64).replacingOccurrences(of: "-", with: "+")
      .replacingOccurrences(of: "_", with: "/")
    let padding = String(repeating: "=", count: (4 - value.utf8.count % 4) % 4)
    guard let bytes = Data(base64Encoded: value + padding), !bytes.isEmpty
    else { throw ChatFailure.signIn }
    self = bytes
  }
}

/// Security.framework imports RSA public keys in PKCS#1 DER format.
private struct SigningKey: Decodable {
  let kid, kty: String?
  let alg, use, n, e: String?
  func publicKey() throws -> SecKey {
    guard kty == "RSA", alg == nil || alg == "RS256", use == nil || use == "sig",
      let n, let e
    else { throw ChatFailure.signIn }
    let modulus = try Data(url64: n)
    let exponent = try Data(url64: e)
    guard (256...1024).contains(modulus.count), exponent.count <= 8 else {
      throw ChatFailure.signIn
    }
    let data = der(0x30, integer(modulus) + integer(exponent))
    let options: [CFString: Any] = [
      kSecAttrKeyType: kSecAttrKeyTypeRSA, kSecAttrKeyClass: kSecAttrKeyClassPublic,
    ]
    guard let key = SecKeyCreateWithData(data as CFData, options as CFDictionary, nil)
    else { throw ChatFailure.signIn }
    return key
  }

  private func integer(_ value: Data) -> Data {
    der(2, value[0] >= 128 ? Data([0]) + value : value)
  }

  private func der(_ tag: UInt8, _ bytes: Data) -> Data {
    let count = bytes.count
    if count < 128 { return Data([tag, UInt8(count)]) + bytes }
    if count < 256 { return Data([tag, 0x81, UInt8(count)]) + bytes }
    return Data([tag, 0x82, UInt8(count >> 8), UInt8(count & 255)]) + bytes
  }
}
