import Foundation
import HyprIPC

package enum ThreadLink {
  /// T3 embeds already escaped command IDs. Treat both path segments as opaque.
  package static func parse(_ input: String) throws -> (environment: String, thread: String) {
    let prefix = "t3-thread://v2/"
    let parts = input.dropFirst(prefix.count).split(
      separator: "/", omittingEmptySubsequences: false)
    guard input.utf8.count <= 16_384, input.hasPrefix(prefix), parts.count == 2,
      parts.allSatisfy({ validSegment(String($0)) })
    else { throw CommandError("Expected a T3 v2 thread link") }
    return (String(parts[0]), String(parts[1]))
  }

  package static func validSegment(_ value: String) -> Bool {
    !value.isEmpty && value != "." && value != ".."
      && value.wholeMatch(of: /(?:[a-zA-Z0-9._~!$&'()*+,=:@;-]|%[a-fA-F0-9]{2})+/) != nil
  }
}
