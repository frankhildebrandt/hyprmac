import Foundation
import HyprBrowserControl
import HyprIPC

package struct SearchEngine: Equatable, Sendable {
  private var template = "https://duckduckgo.com/?q={query}"
  private static let unreserved = CharacterSet(
    charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~")

  init() {}

  init(template: String) throws {
    let parts = template.components(separatedBy: "{query}")
    let example = parts.joined(separator: "test")
    guard parts.count == 2, parts[0].contains("?"), parts[0].hasSuffix("="),
      parts[1].isEmpty || parts[1].hasPrefix("&"),
      let url = URLComponents(string: example), url.scheme == "https", url.fragment == nil,
      (try? BrowserAddress.resolve(example)) != nil
    else { throw CommandError("Expected HTTPS search URL with one {query} parameter") }
    self.template = template
  }

  package static func threadQuery(_ input: String) -> String? {
    let text = input.trimmingCharacters(in: .whitespacesAndNewlines)
    guard text.prefix(3).lowercased() == "@t3",
      text.dropFirst(3).first?.isWhitespace != false
    else { return nil }
    return text.dropFirst(3).trimmingCharacters(in: .whitespacesAndNewlines)
  }

  package func resolve(_ input: String) throws -> String {
    let text = input.trimmingCharacters(in: .whitespacesAndNewlines)
    guard Self.threadQuery(text) == nil else { throw CommandError("Use T3 search") }
    if let url = try? BrowserAddress.resolve(text) { return url }
    guard !text.isEmpty, !BrowserAddress.containsThreadLink(text), text.utf8.count <= 16_384,
      !text.contains("://"),
      !["/", "~/", "./", "../"].contains(where: text.hasPrefix),
      text.firstMatch(of: /^\S+:/) == nil,
      text.rangeOfCharacter(from: .controlCharacters) == nil,
      let query = text.addingPercentEncoding(withAllowedCharacters: Self.unreserved)
    else { throw CommandError("Expected an address or search query") }
    return try BrowserAddress.resolve(template.replacingOccurrences(of: "{query}", with: query))
  }
}
