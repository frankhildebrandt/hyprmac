import Foundation
import HyprIPC

package enum BrowserAddress {
  package static func containsThreadLink(_ input: String) -> Bool {
    let text = (input.removingPercentEncoding ?? input).lowercased()
    return text.contains("t3-thread:") || text.firstMatch(of: /t3-thread\s+[:\/]/) != nil
  }

  package static func resolve(_ input: String) throws -> String {
    if input == "about:blank" { return input }
    guard input.utf8.count <= 16_384, !containsThreadLink(input),
      input.rangeOfCharacter(from: .controlCharacters) == nil,
      let url = URL(string: withScheme(input)),
      let scheme = url.scheme?.lowercased(), ["https", "http"].contains(scheme),
      let host = url.host, !host.isEmpty, url.user == nil, url.password == nil,
      url.port.map({ (1...65535).contains($0) }) ?? true
    else { throw CommandError("Expected HTTP(S) URL without credentials or about:blank") }
    return url.absoluteString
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
