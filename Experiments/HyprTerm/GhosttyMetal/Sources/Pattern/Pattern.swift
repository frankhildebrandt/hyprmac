import Foundation

package enum Boundary: String, CaseIterable {
  case sgr, utf8

  package var key: UInt8 { self == .sgr ? UInt8(ascii: "s") : UInt8(ascii: "u") }

  package var prefix: Data {
    switch self {
    case .sgr: Data("\u{1B}[38;2;0;".utf8)
    case .utf8: Data("界".utf8.prefix(2))
    }
  }

  package var suffix: Data {
    switch self {
    case .sgr: Data("255;0mR\u{1B}[0m".utf8)
    case .utf8: Data("界".utf8.suffix(1))
    }
  }
}

/// Deterministic PTY bytes for the child and for an uninterrupted reference terminal.
package struct Pattern {
  package let pid: Int32

  package init(pid: Int32) {
    self.pid = pid
  }

  package var ready: String { "pid=\(pid) 120x40 READY" }

  package var before: Data {
    let history = (0..<45).map { "\r\nhistory-\($0)" }.joined()
    let normal = history + "\r\nNORMAL pid=\(pid)"
    let alternate = "\u{1B}[?1049h\u{1B}[?2004h\u{1B}[HBEFORE pid=\(pid)"
    return Data((normal + alternate).utf8)
  }

  package var after: Data {
    let style = "\u{1B}[38;2;255;96;32;48;2;24;80;128m"
    let label = "\u{1B}[2J\u{1B}[H\(style)AFTER Ω界 \u{1B}[0m pid=\(pid)"
    return Data((label + "\u{1B}[3;1H[00][01]\u{1B}[9;17H").utf8)
  }

  package static let normal = Data("\u{1B}[?1049l\u{1B}[?2004l\r\nRESTORED".utf8)
}
