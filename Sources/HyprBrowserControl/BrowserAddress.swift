import Foundation
import HyprIPC

package enum BrowserAddress {
  package static func containsThreadLink(_ input: String) -> Bool {
    // A malformed escape can prevent decoding the entire URL, including its scheme.
    let text = (input.removingPercentEncoding ?? input).lowercased()
    return text.firstMatch(of: #/t3-thread\s*(?:[:\\%]|//|/?v[0-9]+/)/#) != nil
  }

  package static func resolve(_ input: String) throws -> String {
    guard !containsThreadLink(input) else { throw CommandError("Use a native T3 tab") }
    return try storedAddress(input)
  }

  /// Legacy HTTP records may contain a link in their query or fragment.
  package static func storedAddress(_ input: String) throws -> String {
    if input == "about:blank" { return input }
    return try BrowserWebAddress.normalized(withScheme(input))
  }

  private static func withScheme(_ input: String) -> String {
    if input.contains("://") { return input }
    let authority = input.prefix { !"/?#".contains($0) }
    let host = authority.prefix { $0 != ":" }.lowercased()
    if host == "localhost" || host == "127.0.0.1" || authority.hasPrefix("[::1]") {
      return "http://" + input
    }
    return host.contains(".") ? "https://" + input : input
  }
}
