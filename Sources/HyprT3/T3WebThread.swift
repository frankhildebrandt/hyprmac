import Foundation

package struct T3WebThread: Hashable, Sendable {
  package let environmentID: String
  package let threadID: String
  package let path: String

  package func address(on desktop: T3Desktop) -> String? {
    guard environmentID.utf8.elementsEqual(desktop.environmentID.utf8) else { return nil }
    let address = desktop.origin.absoluteString + path
    return address.utf8.count <= Self.maximumBytes ? address : nil
  }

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

  /// Recognize even malformed user input without treating T3's other views as threads.
  package static func isThreadPath(_ path: String) -> Bool {
    let decoded = path.removingPercentEncoding ?? path
    let segments = decoded.dropFirst().split(separator: "/", omittingEmptySubsequences: false)
    if decoded.contains("\\") || segments.contains(".") || segments.contains("..") { return true }
    guard segments.count >= 2 else { return false }
    let first = segments[0].lowercased()
    return first == "threads" || !reserved.contains(first)
  }

  package init?(link: String) {
    self.init(link: link, prefixes: [Self.v2, Self.hosted, Self.origin])
  }

  package init?(localLink: String, on desktop: T3Desktop) {
    self.init(link: localLink, prefixes: [desktop.origin.absoluteString + "/"])
    guard address(on: desktop) != nil else { return nil }
  }

  private init?(link: String, prefixes: [String]) {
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
    path = "/" + first + "/" + second
    guard path.utf8.count <= Self.maximumBytes else { return nil }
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
