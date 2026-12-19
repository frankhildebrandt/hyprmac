import Foundation
import HyprIPC
import Synchronization
import TerminalWindow
import Testing
import VTSession

private func exampleLink(disguised: Bool = false) throws -> TerminalLink {
  let terminal = try Terminal()
  let address = "https://example.net/path?x=3&y=abc#test"
  let label = disguised ? "\u{1B}]8;;\(address)\u{7}Click here\u{1B}]8;;\u{7}" : address
  terminal.write(Data(label.utf8))
  let grid = try #require(Grid(width: 824, height: 500, scale: 1, cellWidth: 10, cellHeight: 20))
  return try #require(try grid.link(x: 14, y: 12, in: terminal))
}

@Test @MainActor
func linkDeliveryLaunchesTheBrowserOnceAndPassesOnlyItsAddressAndDestination() async throws {
  let token = UUID()
  let directory = Endpoint.browser.directory(session: token)
  let calls = Mutex<[String]>([])
  var server: LocalServer?
  defer { server?.stop() }
  var launches = 0
  let link = try exampleLink()
  let targets: [BrowserLinkTarget] = [.newWindow, .newTab, .named("Terminal")]
  for target in targets {
    try await link.open(in: target, session: token) {
      launches += 1
      server = try LocalServer(directory: directory, temporary: true) { line in
        calls.withLock { $0.append(line) }
        return try? Wire.encode([
          "jsonrpc": "2.0", "id": 1,
          "result": ["window": UUID().uuidString, "tab": UUID().uuidString],
        ])
      }
    }
  }
  #expect(launches == 1)
  let requests = calls.withLock { $0 }
  #expect(requests.count == targets.count)
  for (request, target) in zip(requests, targets) {
    let message = try Wire.decode(request)
    #expect(message["method"] as? String == "browser.link.open")
    #expect(
      message["params"] as? [String: String] == ["target": target.rawValue, "url": link.address])
  }
}

@Test @MainActor
func anUnconfirmedLinkCannotLaunchOrContactTheBrowserUntilApproved() async throws {
  let link = try exampleLink(disguised: true)
  let token = UUID()
  let calls = Mutex(0)
  let server = try LocalServer(
    directory: Endpoint.browser.directory(session: token), temporary: true
  ) { _ in
    calls.withLock { $0 += 1 }
    return try? Wire.encode([
      "jsonrpc": "2.0", "id": 1,
      "result": ["window": UUID().uuidString, "tab": UUID().uuidString],
    ])
  }
  defer { server.stop() }
  await #expect(throws: CommandError.self) {
    try await link.open(in: .newWindow, session: token) { Issue.record("Unexpected launch") }
  }
  #expect(calls.withLock { $0 } == 0)
  try await link.open(in: .newWindow, confirmed: true, session: token) {
    Issue.record("Unexpected launch")
  }
  #expect(calls.withLock { $0 } == 1)
}

@Test @MainActor
func aLostBrowserReplyDoesNotCreateAnotherWindow() async throws {
  let link = try exampleLink()
  let token = UUID()
  let calls = Mutex(0)
  let server = try LocalServer(
    directory: Endpoint.browser.directory(session: token), temporary: true
  ) { _ in
    calls.withLock { $0 += 1 }
    return nil
  }
  defer { server.stop() }
  await #expect(throws: CommandError.self) {
    try await link.open(in: .newWindow, session: token) { Issue.record("Unexpected launch") }
  }
  #expect(calls.withLock { $0 } == 1)
}
