import Foundation
import HyprIPC
import Testing

/// Keep one blocking caller per CPU busy while independent servers must still reply.
@Test(arguments: 0..<ProcessInfo.processInfo.activeProcessorCount)
func concurrentLocalClientsReceiveTheirOwnReplies(_ index: Int) throws {
  let session = UUID()
  let root = Endpoint.browser.directory(session: session)
  defer { try? FileManager.default.removeItem(at: root) }
  let server = try LocalServer(directory: root) { _ in String(index) }
  defer { server.stop() }
  #expect(try Endpoint.browser.call("status", session: session) == String(index))
}

@Test func browserAndDesktopDeliverRequestsIndependently() throws {
  let session = UUID()
  let desktop = Endpoint.desktop.directory(session: session)
  let browser = Endpoint.browser.directory(session: session)
  defer {
    for root in [desktop, browser] { try? FileManager.default.removeItem(at: root) }
  }
  let wm = try LocalServer(directory: desktop) { _ in "desktop" }
  defer { wm.stop() }
  let app = try LocalServer(directory: browser) { _ in "browser" }
  defer { app.stop() }
  #expect(try Endpoint.desktop.call("status", session: session) == "desktop")
  #expect(try Endpoint.browser.call("status", session: session) == "browser")
  wm.stop()
  #expect(try Endpoint.browser.call("status", session: session) == "browser")
}

@Test func anEndpointAcceptsOnlyTheCommandsItOwns() throws {
  let request = #"{"jsonrpc":"2.0","id":9,"method":"desktop.status"}"#
  let reply = Wire.reply(request, commands: [Action("browser.status", [], "Status")]) { _ in
    Issue.record("A browser endpoint must reject desktop commands")
    return [:]
  }
  let response = try Wire.decode(#require(reply))
  #expect((response["error"] as? Message)?["code"] as? Int == -32601)
  #expect(response["id"] as? Int == 9)
}

@Test @MainActor func stoppingALocalServerImmediatelyReleasesItsEndpointForTheNextOwner() throws {
  let session = UUID()
  let directory = Endpoint.browser.directory(session: session)
  defer { try? FileManager.default.removeItem(at: directory) }
  var server = try LocalServer(directory: directory) { _ in "initial" }
  defer { server.stop() }
  for generation in 1...8 {
    let previous = server
    previous.stop()
    server = try LocalServer(directory: directory) { _ in String(generation) }
    previous.stop()
    #expect(try Endpoint.browser.call("status", session: session) == String(generation))
  }
}

@Test func stoppingAPreviousOwnerCannotUnlinkAReplacementServersSocket() throws {
  let session = UUID()
  let directory = Endpoint.browser.directory(session: session)
  let previous = Endpoint.browser.directory(session: UUID())
  defer {
    for root in [previous, directory] { try? FileManager.default.removeItem(at: root) }
  }
  let original = try LocalServer(directory: directory) { _ in "original" }
  try FileManager.default.moveItem(at: directory, to: previous)
  let replacement = try LocalServer(directory: directory) { _ in "replacement" }
  defer { replacement.stop() }
  original.stop()
  #expect(throws: CommandError.self) { try LocalServer(directory: directory) { _ in nil } }
  #expect(try Endpoint.browser.call("status", session: session) == "replacement")
}

@Test @MainActor func stoppingTheListenerDoesNotWaitForAnAlreadyAcceptedClient() async throws {
  let session = UUID()
  let directory = Endpoint.browser.directory(session: session)
  defer { try? FileManager.default.removeItem(at: directory) }
  let (accepted, signal) = AsyncStream<Void>.makeStream()
  let resume = DispatchSemaphore(value: 0)
  let server = try LocalServer(directory: directory) { _ in
    signal.yield()
    return resume.wait(timeout: .now() + 5) == .success ? "finished" : "timed out"
  }
  defer { server.stop() }
  let client = Task<String, Error>.detached {
    defer { signal.finish() }
    return try await withCheckedThrowingContinuation { reply in
      DispatchQueue(label: "HyprMacTests.socket").async {
        reply.resume(with: Result { try Endpoint.browser.call("status", session: session) })
      }
    }
  }
  var events = accepted.makeAsyncIterator()
  try #require(await events.next() != nil)
  server.stop()
  resume.signal()
  let replacement = try LocalServer(directory: directory) { _ in "new" }
  defer { replacement.stop() }
  #expect(try await client.value == "finished")
  #expect(try Endpoint.browser.call("status", session: session) == "new")
}
