import Foundation

package struct Scrollback: CustomStringConvertible {
  let elapsed: Duration
  package let history: Int
  package let first: Int
  package let lastArchived: Int

  init(server: Server, elapsed: Duration) throws {
    self.elapsed = elapsed
    let count = try server.command("display", "-p", "#{history_size}")
    let archived = try server.command("capture-pane", "-p", "-S", "-", "-E", "-1")
      .split(separator: "\n", omittingEmptySubsequences: false)
    let visible = try server.command("capture-pane", "-p")
      .split(separator: "\n", omittingEmptySubsequences: false)
    history = archived.count
    guard Int(count) == history, (1...1000).contains(history), visible.count == 39 else {
      throw Failure("History \(history)/\(count), visible \(visible.count)")
    }

    lastArchived = 10_000 - visible.count
    first = lastArchived - history + 1
    for (offset, line) in (archived + visible).enumerated() {
      let marker = String(format: "line-%05d!", first + offset)
      guard line.utf8.count == 78, line.hasSuffix(marker) else {
        throw Failure("Expected \(marker), got \(line)")
      }
    }
  }

  package var description: String {
    "history=\(history) [\(first)...\(lastArchived)] visible=39 [\(lastArchived + 1)...10000] contiguous"
  }
}
