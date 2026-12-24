import AppKit
import Security

package enum VoiceKey: String, Sendable, Identifiable {
  case openai, groq
  package var id: String { rawValue }

  package static func isPaste(_ key: String?, flags: NSEvent.ModifierFlags) -> Bool {
    key?.lowercased() == "v"
      && flags.intersection([.command, .option, .control, .shift, .function]) == .command
  }

  @MainActor package func pasted(from board: NSPasteboard) throws -> String {
    let value =
      board.string(forType: .string)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    try validate(value)
    return value
  }

  private var item: KeychainItem { KeychainItem(account: rawValue) }

  /// Reject recognizable keys for the other provider without requiring one fixed key format.
  func validate(_ key: String) throws {
    let otherPrefix = self == .groq ? "sk-" : "gsk_"
    guard !key.isEmpty, !key.hasPrefix(otherPrefix), key.utf8.count <= 4096,
      key.utf8.allSatisfy({ (33...126).contains($0) })
    else { throw VoiceFailure.key }
  }

  func load() throws -> String {
    guard let data = item.read().data, let key = String(data: data, encoding: .utf8)
    else { throw VoiceFailure.key }
    try validate(key)
    return key
  }

  func save(_ key: String) throws {
    try validate(key)
    let data = Data(key.utf8)
    let result = item.add(data)
    if result == errSecSuccess { return }
    guard result == errSecDuplicateItem, item.update(data) == errSecSuccess
    else { throw VoiceFailure.key }
  }

  func remove() throws {
    let result = item.delete()
    guard result == errSecSuccess || result == errSecItemNotFound else { throw VoiceFailure.key }
  }
}
