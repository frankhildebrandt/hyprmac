import Foundation
import HyprIPC
import Testing

@testable import HyprMacKit

@Test func anMCPPingNeverNeedsAnAppConnection() throws {
  let fixture = try ToolFixture()
  let directory = Endpoint.avatar.directory(session: fixture.session)
  let server = try LocalServer(directory: directory) { _ in
    Issue.record("A ping contacted the app")
    return nil
  }
  defer { server.stop() }
  let client = try ToolConnection(fixture)
  try client.send("ping", id: 8)
  #expect(try client.next()?["id"] as? Int == 8)
}

@Test func changingOnlyAFieldSchemaInvalidatesTheList() throws {
  let fixture = try ToolFixture()
  let contents = try fixture.install(.avatar, catalog: sampleCatalog([sampleTool()]))
  let client = try ToolConnection(fixture)
  try client.initialize()
  try #require(try client.list().count == 1)
  var tool = sampleTool()
  tool["properties"] = ["seconds": ["type": "integer"], "animate": ["type": "boolean"]]
  try sampleCatalog([tool]).write(
    to: contents.appending(path: "Resources/HyprTools.json"), options: .atomic)
  try client.expectChange()
  let schema = try #require(try client.list().first?["inputSchema"] as? Message)
  let properties = try #require(schema["properties"] as? [String: Message])
  #expect(properties["seconds"]?["type"] as? String == "integer")
}

@Test func noNotificationPrecedesTheInitializedHandshake() throws {
  let fixture = try ToolFixture()
  let client = try ToolConnection(fixture)
  try client.send("initialize")
  try #require(try client.next()?["result"] != nil)
  try fixture.install(.voice)
  #expect(try client.next(timeout: 1200) == nil)
  try client.send("notifications/initialized", id: nil)
  try client.expectChange()
}

@Test func oneClientFollowsSocketReplacementNewMethodsAndTheReturnToLegacy() throws {
  let fixture = try ToolFixture()
  let directory = Endpoint.avatar.directory(session: fixture.session)
  let client = try ToolConnection(fixture)
  try client.initialize()
  #expect(try client.list().isEmpty)

  func serve(_ commands: [Action]) throws -> LocalServer {
    try LocalServer(directory: directory) { line in
      Wire.reply(line, commands: commands, app: .avatar) { args in ["received": args] }
    }
  }
  let first = try serve([
    Action("avatar.status", [], "Status"), Action("avatar.say", ["text"], "Speak"),
  ])
  defer { first.stop() }
  try client.expectChange()
  #expect(
    try client.list().compactMap { $0["name"] as? String } == ["avatar_status", "avatar_say"])
  #expect(try client.call("avatar_say", ["text": "old"])["result"] != nil)
  first.stop()

  let second = try serve([
    Action(
      "avatar.say", ["text", "volume"], "Speak with volume",
      schemas: ["volume": #"{"type":"integer","minimum":1}"#]),
    Action("avatar.light.fade", ["enabled"], "Fade the stage light"),
  ])
  defer { second.stop() }
  try client.expectChange()
  let list = try client.list()
  #expect(list.compactMap { $0["name"] as? String } == ["avatar_say", "avatar_light_fade"])
  let schema = try #require(list.first?["inputSchema"] as? Message)
  #expect(schema["required"] as? [String] == ["text", "volume"])
  let removed = try client.call("avatar_status")
  #expect((removed["error"] as? Message)?["code"] as? Int == -32601)
  let old = try client.call("avatar_say", ["text": "old"])
  #expect((old["error"] as? Message)?["code"] as? Int == -32602)
  let changed = try client.call("avatar_say", ["volume": 2, "text": "new"])
  let result = try #require(changed["result"] as? Message)
  let content = try #require(result["content"] as? [[String: String]])
  #expect(content.first?["text"] == #"{"received":["avatar.say","new","2"]}"#)
  let added = try client.call("avatar_light_fade", ["enabled": false])
  #expect(added["result"] != nil)
  second.stop()
  try client.expectChange()
  #expect(try client.list().isEmpty)

  let legacy = try LocalServer(directory: directory) { line in
    Wire.reply(line, commands: []) { _ in [:] }
  }
  defer { legacy.stop() }
  try client.expectChange()
  #expect(try client.list().count == ToolApp.avatar.actions.count)
}

@Test func aSlowPartialRequestCannotStarveIdleNotifications() throws {
  let fixture = try ToolFixture()
  let client = try ToolConnection(fixture)
  try client.initialize()
  try client.send("ping", id: 2)
  try #require(try client.next()?["id"] as? Int == 2)
  try client.write(#"{"jsonrpc":"2.0","#)
  try fixture.install(.voice)
  var notification: Message?
  for _ in 0..<6 where notification == nil {
    try client.write(" ")
    notification = try client.next(timeout: 350)
  }
  #expect(notification?["method"] as? String == "notifications/tools/list_changed")
  try client.write(#""id":3,"method":"ping"}"# + "\n")
  #expect(try client.next()?["id"] as? Int == 3)
}

@Test func anIdleInitializedClientReceivesExactlyOneNotificationPerActualChange() throws {
  let fixture = try ToolFixture()
  let client = try ToolConnection(fixture)
  try client.initialize()
  let catalog = try sampleCatalog([sampleTool()])
  let contents = try fixture.install(.avatar, catalog: catalog)
  let change = try #require(try client.next())
  #expect(change["method"] as? String == "notifications/tools/list_changed")
  #expect(change["id"] == nil)
  try catalog.write(to: contents.appending(path: "Resources/HyprTools.json"), options: .atomic)
  #expect(try client.next(timeout: 1300) == nil)
  try FileManager.default.removeItem(at: contents.deletingLastPathComponent())
  #expect(try client.next()?["method"] as? String == "notifications/tools/list_changed")
}

@Test func initializeDoesNotRecommendToolsTheAppNoLongerOffers() throws {
  let fixture = try ToolFixture()
  try fixture.install(.avatar, catalog: sampleCatalog([sampleTool()]))
  let request = #"{"jsonrpc":"2.0","id":9,"method":"initialize","params":{}}"#
  let response = try fixture.run(["mcp"], input: request + "\n")
  let result = try #require(try Wire.decode(response.output)["result"] as? Message)
  let instructions = try #require(result["instructions"] as? String)
  #expect(!instructions.contains("avatar_prop_list"))
}

@Test func initializeAnnouncesToolListChanges() throws {
  let fixture = try ToolFixture()
  let request = #"{"jsonrpc":"2.0","id":9,"method":"initialize","params":{}}"#
  let response = try fixture.run(["mcp"], input: request + "\n")
  let result = try #require(try Wire.decode(response.output)["result"] as? Message)
  let capabilities = try #require(result["capabilities"] as? Message)
  #expect((capabilities["tools"] as? Message)?["listChanged"] as? Bool == true)
}
