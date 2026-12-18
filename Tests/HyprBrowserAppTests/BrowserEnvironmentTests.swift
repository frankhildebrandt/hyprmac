import Foundation
import HyprBrowserApp
import HyprIPC
import Testing

@Test func isolatedBrowserLaunchCannotFallBackToPersonalFilesOrProfileStorage() throws {
  let session = UUID()
  let target = try BrowserEnvironment(sessionID: session.uuidString)
  let root = Endpoint.browser.directory(session: session)
  #expect(target.root == root)
  #expect(target.config == root.appendingPathComponent("config.lua"))
  #expect(target.database == root.appendingPathComponent("session.sqlite3"))
  #expect(!target.persistWebsiteData)
  #expect(!target.registerGlobalShortcuts)
  #expect(throws: CommandError.self) { try BrowserEnvironment(sessionID: "mistyped") }
  let regular = try BrowserEnvironment(sessionID: nil)
  #expect(regular.root == Endpoint.browser.directory(session: nil))
  #expect(regular.persistWebsiteData)
  #expect(regular.registerGlobalShortcuts)
}

@Test @MainActor func isolatedTrafficIsRestrictedToTheLocalTestServer() throws {
  let test = try BrowserEnvironment(sessionID: UUID().uuidString)
  let real = try BrowserEnvironment(sessionID: nil)
  #expect(test.allows(URL(string: "http://127.0.0.1:8080/a")!))
  #expect(test.allows(URL(string: "about:blank")!))
  #expect(!test.allows(URL(string: "https://example.com")!))
  #expect(!test.allows(URL(string: "https://127.0.0.1.example.org")!))
  #expect(real.allows(URL(string: "https://example.com")!))
}
