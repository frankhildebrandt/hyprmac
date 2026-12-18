import Foundation

public struct T3WebThread: Hashable, Sendable {
  public let environmentID: String
  public let threadID: String
  public let address: String

  private static let origin = "https://app.t3.codes/"
  private static let hosted = origin + "threads/"
  private static let v2 = "t3-thread://v2/"
  private static let forbidden = CharacterSet.controlCharacters
    .union(.whitespacesAndNewlines).union(CharacterSet(charactersIn: "\\?"))
  private static let maximumBytes = 16_384
  private static let allowed = CharacterSet(
    charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789_-")

  // T3's NON_THREAD_SEGMENTS and top-level views in its web router share this origin.
  private static let reserved: Set<String> = [
    "api", "assets", "attachments", "draft", "mcp", "oauth", "projects", "settings",
    "threads", "linked", "new", "issues", "workflows", "usage", "pull-requests", "welcome",
    "pair", "guest", "connect", "connect-agent", "approve-agent",
  ]

  public init?(link: String) {
    let prefixes = [Self.v2, Self.hosted, Self.origin]
    guard link.utf8.count <= Self.maximumBytes,
      let prefix = prefixes.first(where: { link.hasPrefix($0) })
    else { return nil }
    let parts = link.dropFirst(prefix.count).split(
      separator: "/", maxSplits: prefix == Self.v2 ? 1 : 2, omittingEmptySubsequences: false)
    guard parts.count == 2,
      let environment = Self.id(parts[0], prefix: prefix),
      let thread = Self.id(parts[1], prefix: prefix),
      !Self.reserved.contains(environment.lowercased()),
      let first = environment.addingPercentEncoding(withAllowedCharacters: Self.allowed),
      let second = thread.addingPercentEncoding(withAllowedCharacters: Self.allowed)
    else { return nil }
    environmentID = environment
    threadID = thread
    address = Self.origin + first + "/" + second
    guard address.utf8.count <= Self.maximumBytes else { return nil }
  }

  /// V2 IDs already contain literal escapes. Only web routes add a layer of percent encoding.
  private static func id(_ part: Substring, prefix: String) -> String? {
    if prefix == hosted {
      guard part.wholeMatch(of: /[A-Za-z0-9_%-]+(?:\.+[A-Za-z0-9_%-]+)*/) != nil
      else { return nil }
    } else {
      guard part.wholeMatch(of: /(?:[a-zA-Z0-9._~!$&'()*+,=:@;\/-]|%[a-fA-F0-9]{2})+/) != nil
      else { return nil }
    }
    guard let value = prefix == v2 ? String(part) : part.removingPercentEncoding,
      value.rangeOfCharacter(from: forbidden) == nil,
      value.components(separatedBy: "/").allSatisfy({ !$0.isEmpty && $0 != "." && $0 != ".." })
    else { return nil }
    return value
  }
}
