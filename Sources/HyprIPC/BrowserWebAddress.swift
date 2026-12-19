import Foundation

/// A link from another app is always an explicit HTTP(S) URL. Never guess a scheme or search.
package enum BrowserWebAddress {
  package static let maximumBytes = 16_384

  package static func link(_ input: String) throws -> String {
    guard !input.contains("\\"), input.rangeOfCharacter(from: .whitespacesAndNewlines) == nil,
      input.prefix(8).lowercased().hasPrefix("http://")
        || input.prefix(8).lowercased() == "https://"
    else { throw CommandError("Expected an explicit HTTP(S) link") }
    return try normalized(input)
  }

  /// Browser navigation and stored tabs may contain characters Foundation will escape.
  package static func normalized(_ input: String) throws -> String {
    guard input.utf8.count <= maximumBytes, input.rangeOfCharacter(from: .controlCharacters) == nil,
      let url = URL(string: input), url.absoluteString.utf8.count <= maximumBytes,
      let scheme = url.scheme?.lowercased(), ["https", "http"].contains(scheme),
      let host = url.host, !host.isEmpty, url.user == nil, url.password == nil,
      url.port.map({ (1...65535).contains($0) }) ?? true
    else { throw CommandError("Expected HTTP(S) URL without credentials") }
    return url.absoluteString
  }
}
