import Foundation
import HyprIPC

private struct SessionIndex: Codable, Equatable {
  let profiles: [BrowserWorkspace]
  let windows: [UUID]

  init(_ session: BrowserSession) {
    profiles = session.workspaces
    windows = session.windows.map(\.id)
  }
}

package final class BrowserStore {
  private let db: SQLiteRecords
  package private(set) var session = BrowserSession()

  package init(file: URL) throws {
    db = try SQLiteRecords(file: file, initial: SessionIndex(session))
    guard let index = try db.read("session", as: SessionIndex.self) else {
      throw CommandError("Missing browser session index")
    }
    session.workspaces = index.profiles
    session.windows = try index.windows.map(db.loadWindow)
    try session.checkIntegrity()
  }

  /// Publish the new session only after its transaction has committed.
  @discardableResult
  package func update<T>(_ edit: (inout BrowserSession) throws -> T) throws -> T {
    var next = session
    let result = try edit(&next)
    guard next != session else { return result }
    let index = SessionIndex(next)
    try db.transaction {
      if index != SessionIndex(session) { try db.write("session", index) }
      for window in session.windows where !index.windows.contains(window.id) {
        try db.saveWindow(nil, replacing: window)
      }
      for window in next.windows {
        let old = session.windows.first { $0.id == window.id }
        if old != window { try db.saveWindow(window, replacing: old) }
      }
    }
    session = next
    return result
  }
}
