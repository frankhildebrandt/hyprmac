import Foundation
import HyprBrowserControl
import HyprIPC
import HyprT3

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

  /// Only user input passes through this check. Page navigation retains normal URL semantics.
  package static func isThreadInput(_ text: String) -> Bool {
    if threadQuery(text) != nil || BrowserAddress.containsThreadLink(text) { return true }
    let address = text.contains("://") ? text : "https://" + text
    guard let url = URL(string: address, encodingInvalidCharacters: false),
      var host = url.host?.lowercased()
    else {
      let decoded = (text.removingPercentEncoding ?? text).lowercased()
      return decoded.firstMatch(of: #/(?:^|[^a-z0-9._-])app\.t3\.codes\.?(?::[0-9]*)?//#) != nil
    }
    if host.last == "." { host.removeLast() }
    return host == "app.t3.codes" && T3WebThread.isThreadPath(url.path(percentEncoded: true))
  }

  /// A loopback route only belongs to T3 after its origin matches the running desktop.
  package static func localThreadInput(_ text: String, on desktop: T3Desktop? = nil) -> String? {
    let address = text.hasPrefix("127.0.0.1:") || text.hasPrefix("[::1]:") ? "http://" + text : text
    guard let url = URL(string: address), url.scheme?.lowercased() == "http",
      let host = url.host, ["127.0.0.1", "::1", "[::1]"].contains(host), url.port != nil,
      T3WebThread.isThreadPath(url.path(percentEncoded: true))
    else { return nil }
    if let desktop, host != desktop.origin.host || url.port != desktop.origin.port { return nil }
    return address
  }

  package func resolve(_ input: String) throws -> String {
    let text = input.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !Self.isThreadInput(text) else { throw CommandError("Use T3 search") }
    if let url = try? BrowserAddress.resolve(text) { return url }
    guard !text.isEmpty, text.utf8.count <= 16_384,
      !text.contains("://"),
      !["/", "~/", "./", "../"].contains(where: text.hasPrefix),
      text.firstMatch(of: /^\S+:/) == nil,
      text.rangeOfCharacter(from: .controlCharacters) == nil,
      let query = text.addingPercentEncoding(withAllowedCharacters: Self.unreserved)
    else { throw CommandError("Expected an address or search query") }
    return try BrowserAddress.resolve(template.replacingOccurrences(of: "{query}", with: query))
  }
}
