import Foundation
import HyprAvatarControl
import HyprIPC
import Security

/// Keeps the keys for the voice in the keychain of this Mac. No command takes one. Keys in the Lua configuration go
/// first and lie there as plain text.
enum VoiceKeychain {
  private static func item(_ service: VoiceService) -> [String: Any] {
    let account =
      switch service {
      case .cloud: "google-text-to-speech"
      case .gemini: "google-gemini"
      case .elevenLabs: "elevenlabs"
      }
    return [
      kSecClass as String: kSecClassGenericPassword,
      kSecAttrService as String: "de.frankhildebrandt.HyprAvatar",
      kSecAttrAccount as String: account,
    ]
  }

  @discardableResult static func validated(_ key: String) throws -> String {
    guard 1...512 ~= key.utf8.count, key.utf8.allSatisfy({ 33...126 ~= $0 }) else {
      throw CommandError("Expected one API key without spaces")
    }
    return key
  }

  /// The stored key, or nothing if there is none. macOS may ask the user first, so this does not belong on the main
  /// thread.
  static func load(_ service: VoiceService) throws -> String? {
    var query = item(service)
    query[kSecReturnData as String] = true
    var value: CFTypeRef?
    return try key(SecItemCopyMatching(query as CFDictionary, &value), value as? Data)
  }

  /// The answer of the keychain. Only a missing entry means that there is no key.
  static func key(_ result: OSStatus, _ data: Data?) throws -> String? {
    if result == errSecItemNotFound { return nil }
    try check(result)
    return try validated(String(decoding: data ?? Data(), as: UTF8.self))
  }

  static func save(_ key: String, for service: VoiceService) throws {
    let data = Data(try validated(key).utf8)
    var entry = item(service)
    entry[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
    entry[kSecValueData as String] = data
    var result = SecItemAdd(entry as CFDictionary, nil)
    if result == errSecDuplicateItem {
      result = SecItemUpdate(
        item(service) as CFDictionary, [kSecValueData as String: data] as CFDictionary)
    }
    try check(result)
  }

  static func remove(_ service: VoiceService) throws {
    let result = SecItemDelete(item(service) as CFDictionary)
    if result != errSecItemNotFound { try check(result) }
  }

  private static func check(_ result: OSStatus) throws {
    guard result == errSecSuccess else {
      let reason = SecCopyErrorMessageString(result, nil) as String?
      throw CommandError("Keychain: " + (reason ?? "Error \(result)"))
    }
  }
}
