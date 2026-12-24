import Foundation
import Synchronization
import Testing

@testable import HyprIPC
@testable import HyprMacKit

@Test func invalidUTF8InAnInstalledCatalogHidesTheAppWithoutRepairingTheText() throws {
  let fixture = try ToolFixture()
  let description = "\u{FFFD}ulse 🌍"
  var tool = sampleTool()
  tool["description"] = description
  var data = try sampleCatalog([tool])
  let contents = try fixture.install(.avatar, catalog: data)
  let discovery = ToolDiscovery(session: fixture.session)
  #expect(discovery.commands().map(\.description) == [description])
  let marker = try #require(data.range(of: Data("\u{FFFD}".utf8)))
  data.replaceSubrange(marker, with: [0xFF])
  try data.write(to: contents.appending(path: "Resources/HyprTools.json"))
  #expect(discovery.commands().isEmpty)
}

@Test func invalidUTF8CannotReuseACatalogContainingARealReplacementCharacter() throws {
  let fixture = try ToolFixture()
  let directory = Endpoint.avatar.directory(session: fixture.session)
  let description = "\u{FFFD}ulse 🌍"
  let action = Action("avatar.live.pulse", [], description)
  let line = try Wire.encode([
    "jsonrpc": "2.0", "id": 1, "result": ToolApp.avatar.catalog([action]),
  ])
  let valid = Data((line + "\n").utf8)
  let marker = try #require(valid.range(of: Data("\u{FFFD}".utf8)))
  let reply = Mutex(valid)
  let server = try LocalServer(
    directory: directory, temporary: false,
    connection: { fd in
      guard (try? LocalSocket.readLine(fd)) != nil else { return }
      let socket = FileHandle(fileDescriptor: fd, closeOnDealloc: false)
      try? socket.write(contentsOf: reply.withLock { $0 })
    })
  defer { server.stop() }
  let discovery = ToolDiscovery(session: fixture.session)
  #expect(discovery.commands().map(\.description) == [description])
  reply.withLock { $0.replaceSubrange(marker, with: [0xFF]) }
  #expect(discovery.commands().isEmpty)
  reply.withLock { $0 = valid }
  #expect(discovery.commands().map(\.description) == [description])
}

@Test(arguments: [
  (#"{"code":-32601}"#, 0),
  (#"{"code":-32601,"message":false}"#, 0),
  (#"{"code":-32601,"message":"Unknown method"}"#, ToolApp.avatar.actions.count),
  (
    #"{"code":-32601,"message":"Unknown method","data":{"method":"tools/catalog"}}"#,
    ToolApp.avatar.actions.count
  ),
])
func legacyToolsRequireAMethodNotFoundErrorWithAStringMessage(_ error: String, _ count: Int) throws
{
  let fixture = try ToolFixture()
  let directory = Endpoint.avatar.directory(session: fixture.session)
  let server = try LocalServer(directory: directory) { _ in
    #"{"jsonrpc":"2.0","id":1,"error":\#(error)}"#
  }
  defer { server.stop() }
  #expect(ToolDiscovery(session: fixture.session).commands().count == count)
}

@Test func malformedLegacyErrorsHideToolsUntilTheRunningServerRecovers() throws {
  let fixture = try ToolFixture()
  try fixture.install(.avatar)
  let directory = Endpoint.avatar.directory(session: fixture.session)
  func catalog(_ type: String) throws -> String {
    let action = Action(
      "avatar.light.fade", ["seconds"], "Fade", schemas: ["seconds": #"{"type":"\#(type)"}"#])
    return try Wire.encode([
      "jsonrpc": "2.0", "id": 1, "result": ToolApp.avatar.catalog([action]),
    ])
  }
  let reply = Mutex(try catalog("number"))
  let server = try LocalServer(directory: directory) { _ in reply.withLock { $0 } }
  defer { server.stop() }
  let client = try ToolConnection(fixture)
  try client.initialize()
  var counts = [try client.list().count]
  let changed = try catalog("integer")
  let malformed = #"{"jsonrpc":"2.0","id":1,"error":{"code":-32601}}"#
  for next in [changed, malformed, changed] {
    reply.withLock { $0 = next }
    try client.expectChange()
    counts.append(try client.list().count)
    if next == malformed {
      let action = try client.call("avatar_status")
      #expect((action["error"] as? Message)?["code"] as? Int == -32601)
    }
  }
  #expect(counts == [1, 1, 0, 1])
}
