import Foundation
import HyprIPC
import Testing

@testable import HyprMacKit

@Test func explicitStringFieldsOverrideTheOldTypeOfAnUnchangedParameterName() throws {
  let fixture = try ToolFixture()
  let directory = Endpoint.voice.directory(session: fixture.session)
  let command = Action(
    "voice.update.automatic", ["enabled"], "Select the update policy", stringFields: ["enabled"])
  let server = try LocalServer(directory: directory) { line in
    Wire.reply(line, commands: [command], app: .voice) { args in
      #expect(args == ["voice.update.automatic", "manual"])
      return ["ok": true]
    }
  }
  defer { server.stop() }
  let cli = try fixture.run(["voice", "update", "automatic", "manual"])
  #expect(cli.status == 0)
  let mcp = try fixture.call("voice_update_automatic", arguments: ["enabled": "manual"])
  #expect(mcp["result"] != nil)
  let old = try fixture.call("voice_update_automatic", arguments: ["enabled": true])
  #expect((old["error"] as? Message)?["code"] as? Int == -32602)
}

@Test func anInvalidTestIdentifierNeverSelectsTheLiveDesktop() throws {
  #expect(throws: CommandError.self) {
    try ToolDiscovery(environment: ["HYPRMAC_TEST_SESSION": "invalid"])
  }
  let token = UUID()
  let discovery = try ToolDiscovery(environment: ["HYPRMAC_TEST_SESSION": token.uuidString])
  #expect(discovery.session == token)
}

@Test func mcpChecksJSONTypesBeforeConvertingArgumentsToIPCStrings() throws {
  let fixture = try ToolFixture()
  let directory = Endpoint.avatar.directory(session: fixture.session)
  let command = Action(
    "avatar.demo", ["label", "card", "enabled", "offset"], "Show a card",
    schemas: ["card": #"{"type":"object"}"#])
  let server = try LocalServer(directory: directory) { line in
    Wire.reply(line, commands: [command], app: .avatar) { args in
      #expect(args == ["avatar.demo", "test", "{}", "true", "3"])
      return ["ok": true]
    }
  }
  defer { server.stop() }
  let args: Message = ["label": "test", "card": [:], "enabled": true, "offset": 3]
  let reply = try fixture.call("avatar_demo", arguments: args)
  #expect(reply["result"] != nil)
  let changes: [Message] = [
    ["label": ["text": "test"]], ["card": "{}"], ["enabled": "true"], ["offset": "3"],
    ["enabled": 1], ["offset": true], ["offset": 1.5], ["extra": 0],
  ]
  for change in changes {
    let response = try fixture.call(
      "avatar_demo", arguments: args.merging(change) { _, rhs in rhs })
    #expect((response["error"] as? Message)?["code"] as? Int == -32602)
  }
}

@Test func bothClientsForwardANewerNestedObjectToTheServerThatAdvertisedIt() throws {
  let fixture = try ToolFixture()
  let directory = Endpoint.avatar.directory(session: fixture.session)
  let display = #"{"card":{"flow":"flowchart LR\n  a --> b"}}"#
  let schema = """
    {"type":"object","properties":{"card":{"type":"object","properties":{
      "flow":{"anyOf":[{"type":"object"},{"type":"string"}]}
    }}}}
    """
  let command = Action(
    "avatar.display.set", ["display"], "Display a diagram", schemas: ["display": schema])
  let server = try LocalServer(directory: directory) { line in
    Wire.reply(line, commands: [command], app: .avatar) { args in
      #expect(args == ["avatar.display.set", display])
      return ["shown": "flow"]
    }
  }
  defer { server.stop() }
  let cli = try fixture.run(["avatar", "display", "set", display])
  #expect(cli.status == 0)
  let mcp = try fixture.call("avatar_display_set", arguments: ["display": Wire.decode(display)])
  let result = try #require(mcp["result"] as? Message)
  let content = try #require(result["content"] as? [[String: String]])
  #expect(content.first?["text"] == cli.output.trimmingCharacters(in: .newlines))
}

@Test func toolsListUsesTheSameCatalogAsHelp() throws {
  let fixture = try ToolFixture()
  try fixture.install(.avatar, catalog: sampleCatalog([sampleTool()]))
  let line = #"{"jsonrpc":"2.0","id":9,"method":"tools/list"}"#
  let response = try fixture.run(["mcp"], input: line + "\n")
  let reply = try Wire.decode(response.output)
  let result = try #require(reply["result"] as? Message)
  let tools = try #require(result["tools"] as? [Message])
  #expect(tools.compactMap { $0["name"] as? String } == ["avatar_light_fade"])
  let schema = try #require(tools.first?["inputSchema"] as? Message)
  #expect(schema["required"] as? [String] == ["seconds", "animate"])
  let properties = try #require(schema["properties"] as? [String: Message])
  #expect(properties["animate"]?["type"] as? String == "boolean")
}

@Test func invalidCLIValuesNeverReachANewAction() throws {
  let fixture = try ToolFixture()
  let directory = Endpoint.avatar.directory(session: fixture.session)
  let command = Action(
    "avatar.demo", ["speed", "count", "enabled", "mode", "scene"], "A new typed action",
    schemas: [
      "speed": #"{"type":"number","minimum":0}"#,
      "count": #"{"type":"integer","maximum":10}"#,
      "enabled": #"{"type":"boolean"}"#,
      "mode": #"{"type":"string","enum":["fast","slow"]}"#,
      "scene": #"{"type":"object"}"#,
    ])
  let server = try LocalServer(directory: directory) { line in
    Wire.reply(line, commands: [command], app: .avatar) { args in
      #expect(args == ["avatar.demo", "1.5", "3", "true", "fast", "{}"])
      return [:]
    }
  }
  defer { server.stop() }
  let args = ["avatar.demo", "1.5", "3", "true", "fast", "{}"]
  #expect(try fixture.run(args).status == 0)
  for (index, bad) in [
    (1, "nan"), (1, "-1"), (2, "3.4"), (2, "11"), (3, "yes"), (4, "x"), (5, "[]"),
  ] {
    var changed = args
    changed[index] = bad
    #expect(try fixture.run(changed).status != 0)
  }
}

@Test func theCLIForwardsANewMethodAndChangedParametersToTheRunningServer() throws {
  let fixture = try ToolFixture()
  let directory = Endpoint.avatar.directory(session: fixture.session)
  let server = try LocalServer(directory: directory) { line in
    let actions = [
      Action("avatar.light.fade", ["seconds", "animate"], "Fade the stage light"),
      Action("avatar.silence", ["duration"], "Stay quiet"),
    ]
    return Wire.reply(line, commands: actions, app: .avatar) { args in
      ["received": args]
    }
  }
  defer { server.stop() }
  for args in [
    ["avatar", "light", "fade", "12", "true"], ["avatar.light.fade", "12", "true"],
    ["avatar", "silence", "3"],
  ] {
    let call = try fixture.run(args)
    try #require(call.status == 0, "\(call.output)")
    let expected =
      args.contains("silence") ? ["avatar.silence", "3"] : ["avatar.light.fade", "12", "true"]
    #expect(try Wire.decode(call.output)["received"] as? [String] == expected)
  }
  #expect(try fixture.run(["avatar", "status"]).status != 0)
  #expect(try fixture.run(["avatar", "silence"]).status != 0)
}

@Test func helpShowsOnlyDiscoveredToolsInTheirDeclaredCLIOrder() throws {
  let fixture = try ToolFixture()
  try fixture.install(.avatar, catalog: sampleCatalog([sampleTool()]))
  let help = try fixture.run(["--help"])
  #expect(help.status == 0)
  let rows = help.output.split(separator: "\n")
  #expect(rows.count == 2)
  #expect(rows.last == "hyprmacctl avatar light fade <seconds> <animate> - Fade the stage light")
}

@Test func aLiveTerminalOwnsTheFontRangeEvenWhenTheFieldSchemasMatch() throws {
  let fixture = try ToolFixture()
  let client = try ToolConnection(fixture)
  let directory = Endpoint.terminal(client.processIdentifier).directory(session: fixture.session)
  let command = Action(
    "terminal.view.set", ["key", "value"], "Set the font size from 8 to 72.",
    stringFields: ["key", "value"],
    choices: ["key": TerminalViewCommand.Key.allCases.map(\.rawValue)])
  let original = try #require(ToolApp.terminal.actions.first { $0.name == command.name })
  #expect(try Wire.encode(original.properties) == Wire.encode(command.properties))
  let server = try LocalServer(directory: directory, temporary: true) { line in
    Wire.reply(line, commands: [command], app: .terminal) { args in
      #expect(args == ["terminal.view.set", "font_size", "60"])
      return ["accepted": true]
    }
  }
  defer { server.stop() }
  let result = try client.call("terminal_view_set", ["key": "font_size", "value": "60"])
  #expect(result["result"] != nil)
  for invalid: Message in [["key": "font_size", "value": 60], ["key": "font_size"]] {
    let reply = try client.call("terminal_view_set", invalid)
    #expect((reply["error"] as? Message)?["code"] as? Int == -32602)
  }
  #expect(throws: CommandError.self) {
    try Client.request(["terminal.view.set", "font_size", "60"])
  }
}
