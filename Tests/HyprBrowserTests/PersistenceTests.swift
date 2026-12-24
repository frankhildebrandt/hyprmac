import Foundation
import HyprBrowserKit
import SQLite3
import Testing

func execute(_ sql: String, on file: URL) throws {
  var handle: OpaquePointer?
  defer { sqlite3_close(handle) }
  try #require(sqlite3_open(file.path, &handle) == SQLITE_OK)
  try #require(sqlite3_exec(handle, sql, nil, nil, nil) == SQLITE_OK)
}

func withDatabase(_ run: (URL) throws -> Void) throws {
  let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
  try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false)
  defer { try? FileManager.default.removeItem(at: directory) }
  try run(directory.appendingPathComponent("session.sqlite3"))
}

func withController(_ test: (BrowserController) throws -> Void) throws {
  try withDatabase { file in
    try test(BrowserController(store: BrowserStore(file: file)))
  }
}

/// Change one stored field behind the store's back.
func rewrite(_ field: String, to value: String, in record: UUID, on file: URL) throws {
  try execute(
    """
    UPDATE records SET payload = json_set(payload, '\(field)', '\(value)')
    WHERE id = '\(record.uuidString)'
    """, on: file)
}

@Test func sqliteRestoresWindowProfileAndTabIdentitiesAfterReopening() throws {
  try withDatabase { file in
    let original: BrowserSession
    do {
      let store = try BrowserStore(file: file)
      try store.update { session in
        let first = try session.activate("Development")
        let second = try session.activate("Docs")
        try session.open("https://swift.org", in: second)
        try session.open("https://example.org", in: first)
        try session.createWorkspace("private")
        try session.switchWorkspace("private", in: first)
        let selected = try session.open("https://example.com", in: first)
        try session.open("https://swift.org", in: first)
        try session.select(selected, in: first)
        try session.close(first)
      }
      original = store.session
    }
    #expect(try BrowserStore(file: file).session == original)
  }
}

@Test func aRejectedChangeNeverReachesMemoryOrDisk() throws {
  try withDatabase { file in
    let store = try BrowserStore(file: file)
    let original = store.session
    #expect(throws: (any Error).self) {
      try store.update { session in
        let window = try session.activate("Work")
        try session.open("javascript:alert(1)", in: window)
      }
    }
    #expect(store.session == original)
    #expect(try BrowserStore(file: file).session == original)
  }
}

@Test func futureDatabaseVersionsAreRefusedWithoutModifyingTheFile() throws {
  try withDatabase { file in
    try execute("PRAGMA user_version=9", on: file)
    let before = try Data(contentsOf: file)
    #expect(throws: (any Error).self) { try BrowserStore(file: file) }
    #expect(try Data(contentsOf: file) == before)
  }
}

@Test func missingSessionIndexIsNotMistakenForFirstLaunch() throws {
  try withDatabase { file in
    _ = try BrowserStore(file: file)
    try execute("DELETE FROM records WHERE id = 'session'", on: file)
    let before = try Data(contentsOf: file)
    #expect(throws: (any Error).self) { try BrowserStore(file: file) }
    #expect(try Data(contentsOf: file) == before)
  }
}

@Test func anInconsistentProfileReferenceFailsBeforeAnyWindowCanOpen() throws {
  try withDatabase { file in
    let store = try BrowserStore(file: file)
    let id = try store.update { try $0.activate("Work") }
    try rewrite("$.workspace", to: UUID().uuidString, in: id, on: file)
    let before = try Data(contentsOf: file)
    #expect(throws: (any Error).self) { try BrowserStore(file: file) }
    #expect(try Data(contentsOf: file) == before)
  }
}

@Test func aSingleTitleChangeDoesNotRewriteAThousandTabs() throws {
  try withDatabase { file in
    let store = try BrowserStore(file: file)
    let id = try store.update { session in
      let window = session.newWindow()
      for n in 1...1000 { try session.open("https://example.com/\(n)", in: window) }
      return window
    }
    let tab = try #require(try store.session.window(id).tabs.first)
    try execute(
      """
      CREATE TRIGGER forbid_bulk_write BEFORE INSERT ON records
      WHEN length(NEW.payload) > 1024 BEGIN SELECT RAISE(ABORT,'bulk write'); END
      """, on: file)
    try store.update {
      try $0.pageChanged(tab.id, in: id, address: tab.address, title: "First page")
    }
    let restored = try BrowserStore(file: file).session
    #expect(restored == store.session)
    #expect(try restored.window(id).tabs.count == 1000)
  }
}

@Test func aFailedTabWriteRollsBackItsNewWindowAndIndex() throws {
  try withDatabase { file in
    let store = try BrowserStore(file: file)
    let before = store.session
    try execute(
      """
      CREATE TRIGGER reject_tab BEFORE INSERT ON records
      WHEN json_extract(NEW.payload, '$.address') IS NOT NULL
      BEGIN SELECT RAISE(ABORT,'write failure'); END
      """, on: file)
    #expect(throws: (any Error).self) {
      try store.update { session in
        let window = session.newWindow()
        try session.open("https://swift.org", in: window)
      }
    }
    #expect(store.session == before)
    #expect(try BrowserStore(file: file).session == before)
  }
}

@Test func aSessionNeverFollowsASymbolicFileLink() throws {
  try withDatabase { file in
    let alias = file.deletingLastPathComponent().appendingPathComponent("link.sqlite3")
    _ = try BrowserStore(file: file)
    let before = try Data(contentsOf: file)
    try FileManager.default.createSymbolicLink(at: alias, withDestinationURL: file)
    #expect(throws: (any Error).self) { try BrowserStore(file: alias) }
    #expect(try Data(contentsOf: file) == before)
  }
}
