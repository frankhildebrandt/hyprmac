import Foundation
import HyprIPC
import VTSession

public struct TerminalLink: Equatable, Sendable {
  public let address: String
  public let needsConfirmation: Bool
}

extension Grid {
  public func link(x: Double, y: Double, in terminal: Terminal) throws -> TerminalLink? {
    guard (Double(left)..<Double(width - left)).contains(x),
      (Double(top)..<Double(height - top)).contains(y)
    else { return nil }
    let column = (Int(x) - left) / cellWidth
    let row = (Int(y) - top) / cellHeight
    guard column < columns, row < rows,
      let candidate = try terminal.linkCandidate(
        column: column, row: row, limit: BrowserWebAddress.maximumBytes),
      let input = candidate.hyperlink ?? candidate.visibleURL,
      let address = try? BrowserWebAddress.link(input)
    else { return nil }
    let confirm = candidate.hyperlink.map { !$0.utf8.elementsEqual(candidate.text.utf8) } ?? false
    return TerminalLink(address: address, needsConfirmation: confirm)
  }
}

extension Terminal.LinkCandidate {
  /// Only the URL itself is clickable. Keep balanced delimiters inside paths and IPv6 hosts.
  fileprivate var visibleURL: String? {
    let pattern = #/(?:^|[(\[<{"'`“‘=])((?i:https?):\/\/[^<>"`“”‘’]+)/#
    for match in text.matches(of: pattern) {
      let candidate = Self.removingPunctuation(match.1)
      let start = text.utf8.distance(from: text.startIndex, to: candidate.startIndex)
      if (start..<(start + candidate.utf8.count)).contains(byteIndex) {
        return String(candidate)
      }
    }
    return nil
  }

  private static func removingPunctuation(_ text: Substring) -> Substring {
    var excess: [Character: Int] = [:]
    let pairs: [Character: Character] = ["(": ")", "[": "]", "{": "}"]
    for character in text {
      if let closing = pairs[character] {
        excess[closing, default: 0] -= 1
      } else if ")]}".contains(character) {
        excess[character, default: 0] += 1
      }
    }
    var url = text
    while let last = url.last {
      if excess[last, default: 0] > 0 {
        excess[last, default: 0] -= 1
      } else if !".,;:!?'…".contains(last) {
        break
      }
      url.removeLast()
    }
    return url
  }
}
