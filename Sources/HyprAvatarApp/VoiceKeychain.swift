import Foundation
import HyprIPC
import Security

/// Keeps the key for the voice in the keychain of this Mac. Nothing else on the disk or in a command holds it.
enum VoiceKeychain {
  private static var item: [String: Any] {
    [
      kSecClass as String: kSecClassGenericPassword,
      kSecAttrService as String: "de.frankhildebrandt.HyprAvatar",
      kSecAttrAccount as String: "google-text-to-speech",
    ]
  }

  @discardableResult static func validated(_ key: String) throws -> String {
    guard 1...512 ~= key.utf8.count, key.utf8.allSatisfy({ 33...126 ~= $0 }) else {
      throw CommandError("Expected one API key without spaces")
    }
    return key
  }

  /// macOS may ask the user first, so this does not belong on the main thread.
  static func load() -> String? {
    var query = item
    query[kSecReturnData as String] = true
    var value: CFTypeRef?
    guard SecItemCopyMatching(query as CFDictionary, &value) == errSecSuccess,
      let data = value as? Data
    else { return nil }
    return try? validated(String(decoding: data, as: UTF8.self))
  }

  static func save(_ key: String) throws {
    let data = Data(try validated(key).utf8)
    var entry = item
    entry[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
    entry[kSecValueData as String] = data
    var result = SecItemAdd(entry as CFDictionary, nil)
    if result == errSecDuplicateItem {
      result = SecItemUpdate(
        item as CFDictionary, [kSecValueData as String: data] as CFDictionary)
    }
    try check(result)
  }

  static func remove() throws {
    let result = SecItemDelete(item as CFDictionary)
    if result != errSecItemNotFound { try check(result) }
  }

  private static func check(_ result: OSStatus) throws {
    guard result == errSecSuccess else {
      let reason = SecCopyErrorMessageString(result, nil) as String?
      throw CommandError("Keychain: " + (reason ?? "Error \(result)"))
    }
  }
}
