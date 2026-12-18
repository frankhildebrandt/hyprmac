import Foundation
import HyprBrowserKit
import SQLite3
import Testing

private func version(of file: URL) throws -> Int32 {
  var db: OpaquePointer?
  defer { sqlite3_close(db) }
  try #require(sqlite3_open_v2(file.path, &db, SQLITE_OPEN_READONLY, nil) == SQLITE_OK)
  var statement: OpaquePointer?
  defer { sqlite3_finalize(statement) }
  try #require(sqlite3_prepare_v2(db, "PRAGMA user_version", -1, &statement, nil) == SQLITE_OK)
  try #require(sqlite3_step(statement) == SQLITE_ROW)
  return sqlite3_column_int(statement, 0)
}

@Test func aVersionOneSessionKeepsItsIDsAndOnlyRequiresANewerReaderOncePinned() throws {
  try withDatabase { file in
    let profile = UUID()
    let window = UUID()
    let tab = UUID()
    try execute(
      """
      PRAGMA user_version=1;
      CREATE TABLE records (id TEXT PRIMARY KEY, payload TEXT NOT NULL);
      INSERT INTO records VALUES ('session',
        '{"profiles":[{"id":"\(profile)","name":"default"}],"windows":["\(window)"]}');
      INSERT INTO records VALUES ('\(window)',
        '{"id":"\(window)","name":"Docs","isOpen":true,"workspace":"\(profile)",
          "groups":["\(profile)",{"order":["\(tab)"],"selection":"\(tab)"}]}');
      INSERT INTO records VALUES ('\(tab)',
        '{"id":"\(tab)","address":"https://swift.org","title":"Learn Swift"}');
      """, on: file)
    let before = try Data(contentsOf: file)
    let store = try BrowserStore(file: file)
    let original = try store.session.window(window)
    #expect(original.selection == tab)
    #expect(original.tabs.first?.pin == nil)
    #expect(try Data(contentsOf: file) == before)
    try store.update { try $0.rename(window, to: "Development") }
    #expect(try version(of: file) == 1)
    try execute(
      """
      CREATE TRIGGER reject_pin BEFORE INSERT ON records
      WHEN json_extract(NEW.payload, '$.pin') IS NOT NULL
      BEGIN SELECT RAISE(ABORT,'write failure'); END
      """, on: file)
    #expect(throws: (any Error).self) {
      try store.update { try $0.pin(tab, in: window, scope: .window) }
    }
    #expect(try version(of: file) == 1)
    #expect(try BrowserStore(file: file).session == store.session)
    try execute("DROP TRIGGER reject_pin", on: file)
    try store.update { try $0.pin(tab, in: window, scope: .window) }
    let restored = try BrowserStore(file: file).session.window(window)
    #expect(restored.tabs.map(\.id) == [tab])
    #expect(restored.tabs.first?.title == "Learn Swift")
    #expect(restored.tabs.first?.pin?.workspace == profile)
    #expect(try version(of: file) == 2)
  }
}

@Test func t3FirstNativeWriteUpgradesAPinnedSessionAtomically() throws {
  try withDatabase { file in
    let browser = try BrowserController(store: BrowserStore(file: file))
    try browser.execute(["browser.window.activate", "Docs"])
    try browser.execute(["browser.tab.open", "Docs", "example.org"])
    try browser.execute(["browser.tab.pin", "Docs", "current", "workspace"])
    let pinned = browser.session
    let open = ["browser.location.open", "Docs", "new", "t3-thread://v2/env/thread%3A1"]
    try execute(
      """
      CREATE TRIGGER reject_native BEFORE INSERT ON records
      WHEN json_extract(NEW.payload, '$.t3') IS NOT NULL
      BEGIN SELECT RAISE(ABORT,'write failure'); END
      """, on: file)
    #expect(throws: (any Error).self) { try browser.execute(open) }
    #expect(try version(of: file) == 2)
    #expect(try BrowserStore(file: file).session == pinned)
    try execute("DROP TRIGGER reject_native", on: file)
    try browser.execute(open)
    #expect(try version(of: file) == 3)
    #expect(try BrowserStore(file: file).session == browser.session)
  }
}
