import Foundation
import LocalAuthentication
import Security

/// One generic password of HyprVoice. The service, account and access class identify saved entries.
struct KeychainItem {
  let account: String

  private var query: [String: Any] {
    [
      kSecClass as String: kSecClassGenericPassword,
      kSecAttrService as String: "de.frankhildebrandt.HyprVoice",
      kSecAttrAccount as String: account,
    ]
  }

  /// A keychain prompt must never replace the field being dictated into.
  func read() -> (status: OSStatus, data: Data?) {
    var query = query
    let context = LAContext()
    context.interactionNotAllowed = true
    query[kSecUseAuthenticationContext as String] = context
    query[kSecReturnData as String] = true
    var value: CFTypeRef?
    let status = SecItemCopyMatching(query as CFDictionary, &value)
    return (status, value as? Data)
  }

  func add(_ data: Data) -> OSStatus {
    var entry = query
    entry[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
    entry[kSecValueData as String] = data
    return SecItemAdd(entry as CFDictionary, nil)
  }

  func update(_ data: Data) -> OSStatus {
    SecItemUpdate(query as CFDictionary, [kSecValueData as String: data] as CFDictionary)
  }

  func delete() -> OSStatus { SecItemDelete(query as CFDictionary) }
}
