import Foundation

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
}
