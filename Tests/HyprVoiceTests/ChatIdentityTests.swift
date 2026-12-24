import Foundation
import HyprVoice
import Security
import Testing

extension Data {
  fileprivate var url64: String {
    base64EncodedString().replacingOccurrences(of: "+", with: "-")
      .replacingOccurrences(of: "/", with: "_").replacingOccurrences(of: "=", with: "")
  }
}

/// Generate a throwaway issuer in memory. No tokens or keys come from a real account.
final class TestIssuer {
  let key: SecKey
  let keys: Data
  init() throws {
    let attributes: [CFString: Any] = [
      kSecAttrKeyType: kSecAttrKeyTypeRSA, kSecAttrKeySizeInBits: 2048,
      kSecAttrIsPermanent: false,
    ]
    key = try #require(SecKeyCreateRandomKey(attributes as CFDictionary, nil))
    let pub = try #require(SecKeyCopyPublicKey(key))
    let der = try #require(SecKeyCopyExternalRepresentation(pub, nil) as Data?)
    let n = der.dropFirst(9).prefix(256)
    keys = try JSONSerialization.data(withJSONObject: [
      "keys": [
        [
          "kty": "RSA", "alg": "RS256", "kid": "example", "use": "sig", "n": n.url64, "e": "AQAB",
        ]
      ]
    ])
  }
  func token(
    nonce: String, client: String = "registered", subject: String = "user",
    issuer: String = "https://auth.openai.com",
    exp: TimeInterval = Date().timeIntervalSince1970 + 600,
    algorithm: String = "RS256"
  ) throws -> String {
    let header = try JSONSerialization.data(withJSONObject: ["kid": "example", "alg": algorithm])
      .url64
    let body = try JSONSerialization.data(
      withJSONObject: [
        "iss": issuer, "aud": client, "sub": subject,
        "email": "user@example.invalid", "nonce": nonce, "exp": exp,
      ] as [String: Any]
    ).url64
    let message = "\(header).\(body)"
    let sig = try #require(
      SecKeyCreateSignature(
        key, .rsaSignatureMessagePKCS1v15SHA256,
        Data(message.utf8) as CFData, nil) as Data?)
    return message + "." + sig.url64
  }
}

@Test func idTokensMustBeSignedFreshAndBoundToThePendingRegistration() throws {
  let issuer = try TestIssuer()
  let valid = try issuer.token(nonce: "random")
  func verify(_ token: String) throws -> ChatIdentity {
    try ChatIdentity.validate(token, jwks: issuer.keys, client: "registered", nonce: "random")
  }
  #expect(try verify(valid).subject == "user")
  #expect(try verify(valid).email == "user@example.invalid")
  for invalid in [
    try issuer.token(nonce: "random", client: "other"),
    try issuer.token(nonce: "different"),
    try issuer.token(nonce: "random", subject: ""),
    try issuer.token(nonce: "random", issuer: "https://other.invalid"),
    try issuer.token(nonce: "random", exp: 1),
    try issuer.token(nonce: "random", algorithm: "none"),
    try TestIssuer().token(nonce: "random"), "header.body.signature",
  ] {
    #expect(throws: ChatFailure.signIn) { try verify(invalid) }
  }
}
