import Foundation
import HyprIPC
import Synchronization
import Testing

@Test func guessingAnExcludedToolBeforeListingNeverContactsItsApp() throws {
  let fixture = try ToolFixture()
  let directory = Endpoint.voice.directory(session: fixture.session)
  let contacted = Mutex(false)
  let server = try LocalServer(directory: directory) { line in
    contacted.withLock { $0 = true }
    let actions = [Action("voice.demo", [], "A newer voice command")]
    return Wire.reply(line, commands: actions, app: .voice) { _ in ["ok": true] }
  }
  defer { server.stop() }

  let client = try ToolConnection(fixture, toolsets: "avatar")
  let reply = try client.call("voice_demo")
  #expect((reply["error"] as? Message)?["code"] as? Int == -32601)
  #expect(!contacted.withLock { $0 })
  #expect(try fixture.run(["voice", "demo"]).status == 0)
}

@Test func avatarInstructionsRequireBothTheToolsetAndItsTools() throws {
  let fixture = try ToolFixture()
  let contents = try fixture.install(.avatar)
  func instructions(_ toolsets: String) throws -> String {
    let client = try ToolConnection(fixture, toolsets: toolsets)
    try client.send("initialize")
    let result = try #require(try client.next()?["result"] as? Message)
    return try #require(result["instructions"] as? String)
  }
  #expect(try instructions("windows,avatar").contains("avatar_prop_list"))
  #expect(try !instructions("windows").contains("avatar_"))
  try sampleCatalog([]).write(to: contents.appending(path: "Resources/HyprTools.json"))
  #expect(try !instructions("avatar").contains("avatar_"))
}

@Test func anEmptyToolsetTracksOnlyItsOwnInstallAndRunningCatalog() throws {
  let fixture = try ToolFixture()
  let client = try ToolConnection(fixture, toolsets: "avatar")
  try client.initialize()
  try #require(try client.list().isEmpty)

  try fixture.install(.voice)
  #expect(try client.next(timeout: 1300) == nil)
  #expect(try client.list().isEmpty)

  try fixture.install(.avatar, catalog: sampleCatalog([sampleTool()]))
  try client.expectChange()
  let installed = try client.list()
  #expect(installed.compactMap { $0["name"] as? String } == ["avatar_light_fade"])

  let directory = Endpoint.avatar.directory(session: fixture.session)
  let server = try LocalServer(directory: directory) { line in
    let actions = [Action("avatar.rehearse", ["text"], "Rehearse a line")]
    return Wire.reply(line, commands: actions, app: .avatar) { args in ["received": args] }
  }
  defer { server.stop() }
  try client.expectChange()
  let removed = try client.call("avatar_light_fade")
  #expect((removed["error"] as? Message)?["code"] as? Int == -32601)
  let reply = try client.call("avatar_rehearse", ["text": "Hello"])
  let result = try #require(reply["result"] as? Message)
  let content = try #require(result["content"] as? [[String: String]])
  #expect(content.first?["text"] == #"{"received":["avatar.rehearse","Hello"]}"#)
  server.stop()
  try client.expectChange()
  #expect(try client.list().map(Wire.encode) == installed.map(Wire.encode))
}
