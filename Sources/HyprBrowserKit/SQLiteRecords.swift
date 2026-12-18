import Foundation
import HyprIPC
import SQLite3

final class SQLiteRecords {
  private let db: OpaquePointer

  init(file: URL, initial: some Encodable) throws {
    var handle: OpaquePointer?
    let flags = SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE | SQLITE_OPEN_NOFOLLOW
    guard let parent = realpath(file.deletingLastPathComponent().path, nil) else {
      throw CommandError("Missing browser session directory")
    }
    defer { free(parent) }
    let path = String(cString: parent) + "/" + file.lastPathComponent
    guard sqlite3_open_v2(path, &handle, flags, nil) == SQLITE_OK, let handle else {
      let reason = handle.map { String(cString: sqlite3_errmsg($0)) } ?? "out of memory"
      sqlite3_close(handle)
      throw CommandError("Cannot open browser session database: " + reason)
    }
    db = handle
    switch try query("PRAGMA user_version", []) {
    case "0":
      guard try query("SELECT count(*) FROM sqlite_schema", []) == "0" else {
        throw CommandError("Not a browser session database")
      }
      try transaction {
        try execute("CREATE TABLE records (id TEXT PRIMARY KEY, payload TEXT NOT NULL)")
        try write("session", initial)
        try execute("PRAGMA user_version=1")
      }
    case "1", "2", "3": break
    default: throw CommandError("Unsupported browser session version")
    }
  }

  deinit { sqlite3_close(db) }

  /// Older readers would silently strip pin metadata when updating a tab.
  func requirePinSupport() throws {
    if try query("PRAGMA user_version", []) == "1" { try execute("PRAGMA user_version=2") }
  }

  func requireNativeSupport() throws {
    try execute("PRAGMA user_version=3")
  }

  func transaction(_ write: () throws -> Void) throws {
    try execute("BEGIN IMMEDIATE")
    do {
      try write()
      try execute("COMMIT")
    } catch {
      try? execute("ROLLBACK")
      throw error
    }
  }

  func read<T: Decodable>(_ key: String, as type: T.Type) throws -> T? {
    guard let text = try query("SELECT payload FROM records WHERE id = ?", [key]) else {
      return nil
    }
    return try JSONDecoder().decode(type, from: Data(text.utf8))
  }

  func write(_ key: String, _ value: some Encodable) throws {
    let text = String(decoding: try JSONEncoder().encode(value), as: UTF8.self)
    try execute("INSERT OR REPLACE INTO records VALUES (?, ?)", [key, text])
  }

  func remove(_ key: String) throws {
    try execute("DELETE FROM records WHERE id = ?", [key])
  }

  private func execute(_ sql: String, _ bindings: [String] = []) throws {
    _ = try query(sql, bindings)
  }

  private func query(_ sql: String, _ bindings: [String]) throws -> String? {
    var statement: OpaquePointer?
    guard sqlite3_prepare_v2(db, sql, -1, &statement, nil) == SQLITE_OK else { throw failure }
    defer { sqlite3_finalize(statement) }
    let copy = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
    for (index, value) in bindings.enumerated() {
      guard sqlite3_bind_text(statement, Int32(index + 1), value, -1, copy) == SQLITE_OK else {
        throw failure
      }
    }
    switch sqlite3_step(statement) {
    case SQLITE_ROW:
      guard let text = sqlite3_column_text(statement, 0) else {
        throw CommandError("Invalid browser session record")
      }
      return String(cString: text)
    case SQLITE_DONE: return nil
    default: throw failure
    }
  }

  private var failure: CommandError {
    CommandError("Browser database: " + String(cString: sqlite3_errmsg(db)))
  }
}
