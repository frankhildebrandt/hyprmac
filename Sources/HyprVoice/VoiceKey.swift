import AppKit
import LocalAuthentication
import Security

package enum VoiceKey {
  package static func isPaste(_ key: String?, flags: NSEvent.ModifierFlags) -> Bool {
    key?.lowercased() == "v"
      && flags.intersection([.command, .option, .control, .shift, .function]) == .command
  }

  @MainActor package static func pasted(from board: NSPasteboard) throws -> String {
    let value =
      board.string(forType: .string)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    try validate(value)
    return value
  }

  private static var item: [String: Any] {
    [
      kSecClass as String: kSecClassGenericPassword,
      kSecAttrService as String: "de.frankhildebrandt.HyprVoice",
      kSecAttrAccount as String: "openai",
    ]
  }

  static func validate(_ key: String) throws {
    guard !key.isEmpty, key.utf8.count <= 4096,
      key.utf8.allSatisfy({ (33...126).contains($0) })
    else { throw VoiceFailure.key }
  }

  /// A keychain prompt must never replace the field being dictated into.
  static func load() throws -> String {
    var query = item
    let context = LAContext()
    context.interactionNotAllowed = true
    query[kSecUseAuthenticationContext as String] = context
    query[kSecReturnData as String] = true
    var value: CFTypeRef?
    guard SecItemCopyMatching(query as CFDictionary, &value) == errSecSuccess,
      let data = value as? Data, let key = String(data: data, encoding: .utf8)
    else { throw VoiceFailure.key }
    try validate(key)
    return key
  }

  static func save(_ key: String) throws {
    try validate(key)
    let attributes = [kSecValueData as String: Data(key.utf8)]
    var entry = item
    entry[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
    entry[kSecValueData as String] = Data(key.utf8)
    let result = SecItemAdd(entry as CFDictionary, nil)
    if result == errSecSuccess { return }
    guard result == errSecDuplicateItem,
      SecItemUpdate(item as CFDictionary, attributes as CFDictionary) == errSecSuccess
    else { throw VoiceFailure.key }
  }

  static func remove() throws {
    let result = SecItemDelete(item as CFDictionary)
    guard result == errSecSuccess || result == errSecItemNotFound else { throw VoiceFailure.key }
  }
}
