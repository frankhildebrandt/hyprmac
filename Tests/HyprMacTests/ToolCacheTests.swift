import Foundation
import HyprIPC
import Testing

@testable import HyprMacKit

@Test func freshAccessChecksAndInvalidRepliesOverrideAPreviouslyValidCatalog() throws {
  let fixture = try ToolFixture()
  let contents = try fixture.install(.avatar, catalog: sampleCatalog([sampleTool()]))
  let expected = ["avatar.light.fade"]
  let discovery = ToolDiscovery(session: fixture.session)
  let files = FileManager.default
  #expect(discovery.commands().map(\.name) == expected)
  let binary = contents.appending(path: "MacOS/HyprAvatar")
  try files.setAttributes([.posixPermissions: 0o600], ofItemAtPath: binary.path)
  #expect(discovery.commands().isEmpty)
  try files.setAttributes([.posixPermissions: 0o700], ofItemAtPath: binary.path)
  #expect(discovery.commands().map(\.name) == expected)

  let directory = Endpoint.avatar.directory(session: fixture.session)
  let socket = directory.appending(path: "control.sock")
  let server = try LocalServer(directory: directory) { line in
    Wire.reply(line, commands: [Action("avatar.demo", [], "Demo")], app: .avatar) { _ in [:] }
  }
  defer { server.stop() }
  #expect(discovery.commands().map(\.name) == ["avatar.demo"])
  try files.setAttributes([.posixPermissions: 0o644], ofItemAtPath: socket.path)
  #expect(discovery.commands().isEmpty)
  try files.setAttributes([.posixPermissions: 0o600], ofItemAtPath: socket.path)
  #expect(discovery.commands().map(\.name) == ["avatar.demo"])
  server.stop()
  let invalid = try LocalServer(directory: directory) { _ in "{}" }
  defer { invalid.stop() }
  #expect(discovery.commands().isEmpty)
  invalid.stop()
  #expect(discovery.commands().map(\.name) == expected)
}

@Test func onlyIdenticalValidatedBytesFromTheSameAppAndSourceReuseTheirCommands() throws {
  let cache = ToolCatalogCache()
  let data = try sampleCatalog([sampleTool()])
  var parses = 0
  for _ in 0..<3 {
    let commands = try cache.read(.avatar, .bundle(data)) {
      parses += 1
      return try ToolApp.avatar.readCatalog(data)
    }
    #expect(commands.map(\.name) == ["avatar.light.fade"])
  }
  #expect(parses == 1)
  #expect(throws: CommandError.self) {
    try cache.read(.browser, .bundle(data)) { try ToolApp.browser.readCatalog(data) }
  }
  #expect(throws: CommandError.self) {
    try cache.read(.avatar, .reply(data)) { throw CommandError("Missing JSON-RPC envelope") }
  }
  let changed = try sampleCatalog([])
  #expect(
    try cache.read(.avatar, .bundle(changed)) { try ToolApp.avatar.readCatalog(changed) }.isEmpty)
}
