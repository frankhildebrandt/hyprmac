import Foundation
import HyprIPC

package struct BrowserEnvironment: Sendable {
  private let session: UUID?
  package var root: URL { Endpoint.browser.directory(session: session) }
  package var database: URL { root.appendingPathComponent("session.sqlite3") }
  package var config: URL {
    guard session == nil else { return root.appendingPathComponent("config.lua") }
    return FileManager.default.homeDirectoryForCurrentUser
      .appendingPathComponent(".config/hyprbrowser/config.lua")
  }
  package var persistWebsiteData: Bool { session == nil }
  package var registerGlobalShortcuts: Bool { session == nil }

  package func allows(_ url: URL) -> Bool {
    session == nil || url.absoluteString == "about:blank" || url.host == "127.0.0.1"
  }

  package init(sessionID: String?) throws {
    session = sessionID.flatMap(UUID.init(uuidString:))
    guard sessionID == nil || session != nil else { throw CommandError("Invalid browser test ID") }
  }
}
