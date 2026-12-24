import Foundation
import HyprBrowserKit
import Testing

/// Earlier builds raised the version when a session got its first pin or native tab.
@Test(arguments: [1, 2, 3])
func sessionsFromEveryEarlierVersionKeepTheirIDsAndStayWritable(_ version: Int) throws {
  try withDatabase { file in
    let profile = UUID()
    let window = UUID()
    let tab = UUID()
    try execute(
      """
      PRAGMA user_version=\(version);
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
    #expect(original.tabs.first?.title == "Learn Swift")
    #expect(original.tabs.first?.pin == nil)
    #expect(try Data(contentsOf: file) == before)
    try store.update { try $0.pin(tab, in: window, scope: .window) }
    let restored = try BrowserStore(file: file).session
    #expect(restored == store.session)
    #expect(try restored.window(window).tabs.first?.pin?.workspace == profile)
  }
}
