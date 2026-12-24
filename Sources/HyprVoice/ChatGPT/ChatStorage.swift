import CryptoKit
import Foundation
import Security

/// One device-only key protects the account list and rotating credentials, independent of API billing.
@MainActor package struct ChatStorage {
  let file: URL
  let secret: @MainActor () throws -> Data
  package init(file: URL, secret: @escaping @MainActor () throws -> Data) {
    self.file = file
    self.secret = secret
  }

  static let local = ChatStorage(
    file: URL.applicationSupportDirectory.appending(path: "HyprVoice/ChatGPT/accounts"),
    secret: deviceKey)

  package func load() throws -> Data? {
    guard FileManager.default.fileExists(atPath: file.path) else { return nil }
    let blob = try AES.GCM.SealedBox(combined: Data(contentsOf: file))
    return try AES.GCM.open(blob, using: SymmetricKey(data: secret()))
  }

  package func save(_ data: Data) throws {
    let directory = file.deletingLastPathComponent()
    try FileManager.default.createDirectory(
      at: directory, withIntermediateDirectories: true,
      attributes: [.posixPermissions: 0o700])
    let sealed = try AES.GCM.seal(data, using: SymmetricKey(data: secret()))
    guard let contents = sealed.combined else { throw ChatFailure.storage }
    try contents.write(to: file, options: .atomic)
    try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: file.path)
  }

  private static func deviceKey() throws -> Data {
    let item = KeychainItem(account: "chatgpt-accounts")
    let saved = item.read()
    if saved.status == errSecSuccess, let key = saved.data, key.count == 32 { return key }
    guard saved.status == errSecItemNotFound else { throw ChatFailure.storage }
    let key = SymmetricKey(size: .bits256).withUnsafeBytes { Data($0) }
    guard item.add(key) == errSecSuccess else { throw ChatFailure.storage }
    return key
  }
}
