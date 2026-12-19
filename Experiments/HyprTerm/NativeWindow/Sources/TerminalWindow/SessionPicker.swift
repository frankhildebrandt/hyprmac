import Foundation
import Observation

/// Program and folder labels stay in the local picker. Never inspect a command line or scrollback.
@Observable @MainActor public final class SessionPicker {
  public struct Row: Identifiable {
    public let session: TerminalSessionInfo
    public var id: UUID { session.id }
    public var state: TerminalSessionInfo.State { session.state }
    public var program = "HyprTerm"
    public var directory = ""
    public var title: String {
      let prefix = session.toolName.flatMap { $0 == program ? nil : $0 + "  ·  " } ?? ""
      return "\(prefix)\(program)  ·  #\(session.number)"
    }
  }

  private var rows: [Row]
  private var chosen: UUID?
  public var query = "" {
    didSet { if query != oldValue { chosen = nil } }
  }

  public var selection: UUID? {
    guard let chosen else { return matches.first?.id }
    return matches.contains { $0.id == chosen } ? chosen : nil
  }

  public func move(by step: Int) {
    let ids = matches.map(\.id)
    guard !ids.isEmpty else { return }
    guard let selected = selection, let index = ids.firstIndex(of: selected) else {
      chosen = step < 0 ? ids.last : ids.first
      return
    }
    chosen = ids[(index + (step < 0 ? ids.count - 1 : 1)) % ids.count]
  }

  public func remove(_ id: UUID) {
    if selection == id { chosen = id }
    rows.removeAll { $0.id == id }
  }

  public init(sessions: [TerminalSessionInfo]) {
    let order = sessions.filter { $0.state != .current } + sessions.filter { $0.state == .current }
    rows = order.map { Row(session: $0) }
  }

  public var matches: [Row] {
    let words = query.split(whereSeparator: \.isWhitespace)
    return rows.filter { row in
      let label = row.title + " " + row.directory
      return words.allSatisfy {
        label.range(of: $0, options: [.caseInsensitive, .diacriticInsensitive]) != nil
      }
    }
  }

  public func describe(_ id: UUID, program: String, directory: String) {
    guard let index = rows.firstIndex(where: { $0.id == id }) else { return }
    rows[index].program = program
    rows[index].directory = directory
  }
}
