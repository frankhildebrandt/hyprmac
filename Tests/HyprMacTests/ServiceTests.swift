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
