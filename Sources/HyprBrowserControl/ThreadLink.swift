import Foundation
import HyprIPC

package enum ThreadLink {
  /// T3 embeds already escaped command IDs. Everything after the environment is one opaque ID.
  package static func parse(_ input: String) throws -> (environment: String, thread: String) {
    let prefix = "t3-thread://v2/"
    let path = input.dropFirst(prefix.count)
    let parts = path.split(separator: "/", maxSplits: 1, omittingEmptySubsequences: false)
    guard input.utf8.count <= BrowserWebAddress.maximumBytes, input.hasPrefix(prefix),
      parts.count == 2,
      path.split(separator: "/", omittingEmptySubsequences: false).allSatisfy(validSegment)
    else { throw CommandError("Expected a T3 v2 thread link") }
    return (String(parts[0]), String(parts[1]))
  }

  private static func validSegment(_ value: Substring) -> Bool {
    !value.isEmpty && value != "." && value != ".."
      && value.wholeMatch(of: /(?:[a-zA-Z0-9._~!$&'()*+,=:@;-]|%[a-fA-F0-9]{2})+/) != nil
  }
}
