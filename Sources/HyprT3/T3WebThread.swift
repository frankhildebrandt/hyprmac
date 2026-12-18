import Foundation

public struct T3WebThread: Hashable, Sendable {
  public let environmentID: String
  public let threadID: String
  public let address: String

  private static let origin = "https://app.t3.codes/"
  private static let allowed = CharacterSet(
    charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789_-")

  private static let reserved: Set<String> = [
    "api", "assets", "attachments", "draft", "mcp", "oauth", "projects", "settings",
    "threads", "linked", "new", "issues", "workflows", "usage", "pull-requests", "welcome",
    "pair", "guest", "connect", "connect-agent", "approve-agent",
  ]

  public init?(link: String) {
    let v2 = "t3-thread://v2/"
    let prefixes = [v2, Self.origin + "threads/", Self.origin]
    guard let prefix = prefixes.first(where: { link.hasPrefix($0) }) else { return nil }
    let parts = link.dropFirst(prefix.count).split(separator: "/", omittingEmptySubsequences: false)
    func id(_ part: Substring) -> String? {
      guard part.wholeMatch(of: /(?:[a-zA-Z0-9._~!$&'()*+,=:@;-]|%[a-fA-F0-9]{2})+/) != nil,
        let value = prefix == v2 ? String(part) : part.removingPercentEncoding,
        value != ".", value != "..",
        value.wholeMatch(of: /[a-zA-Z0-9._~!$&'()*+,=:@;%-]+/) != nil
      else { return nil }
      return value
    }
    guard parts.count == 2, let environment = id(parts[0]), let thread = id(parts[1]),
      !Self.reserved.contains(environment.lowercased()),
      let first = environment.addingPercentEncoding(withAllowedCharacters: Self.allowed),
      let second = thread.addingPercentEncoding(withAllowedCharacters: Self.allowed)
    else { return nil }
    environmentID = environment
    threadID = thread
    address = Self.origin + first + "/" + second
  }
}
