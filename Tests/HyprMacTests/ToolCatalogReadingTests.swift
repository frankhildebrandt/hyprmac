import Foundation
import HyprIPC
import Testing

@testable import HyprMacKit

func sampleTool(_ name: String = "avatar.light.fade") -> Message {
  [
    "name": name, "description": "Fade the stage light", "fields": ["seconds", "animate"],
    "properties": [
      "seconds": ["type": "number", "minimum": 0] as Message, "animate": ["type": "boolean"],
    ] as Message,
  ]
}

func sampleCatalog(_ commands: [Message], app: ToolApp = .avatar) throws -> Data {
  try Data(
    Wire.encode([
      "version": 1, "bundleIdentifier": app.bundleIdentifier, "commands": commands,
    ]).utf8)
}

@Test(arguments: ToolApp.allCases)
func allExistingActionsRetainTheirMCPSchemasWhenBundled(_ app: ToolApp) throws {
  let commands = try app.readCatalog(app.catalog())
  let restored = try commands.map { try Wire.encode($0.schema) }
  #expect(try restored == app.actions.map { try Wire.encode($0.schema) })
}

@Test func anUnknownMethodRetainsFieldOrderAndSchemaFromTheNewerApp() throws {
  let data = try sampleCatalog([sampleTool()])
  let commands = try ToolApp.avatar.readCatalog(data)
  #expect(commands.map(\.tool) == ["avatar_light_fade"])
  let command = try #require(commands.first)
  #expect(command.fields == ["seconds", "animate"])
  #expect(command.description == "Fade the stage light")
  let seconds = try #require(command.properties["seconds"] as? Message)
  #expect(seconds["type"] as? String == "number")
  #expect(seconds["minimum"] as? Int == 0)
}

@Test(arguments: [
  ["browser.quit"], ["app.new_terminal"], ["unknown.call"], ["avatar..show"],
  ["avatar.x/other"], ["avatar.scene_set"], ["avatar.spin", "avatar.spin"],
  ["avatar.demo.show", "avatar.demo_show"],
])
func aForeignOrAmbiguousMethodRejectsTheEntireCatalog(_ names: [String]) throws {
  let data = try sampleCatalog([sampleTool()] + names.map(sampleTool))
  #expect(throws: CommandError.self) { try ToolApp.avatar.readCatalog(data) }
}

@Test func onlyTheExpectedVersionAndBundleMaySupplyAToolCatalog() throws {
  let valid = try sampleCatalog([sampleTool()])
  let original = try #require(try JSONSerialization.jsonObject(with: valid) as? Message)
  let changes: [Message] = [
    ["version": true], ["version": 2], ["bundleIdentifier": "de.frankhildebrandt.HyprVoice"],
    ["endpoint": "/tmp/control.sock"],
    ["commands": (0...256).map { sampleTool("avatar.tool\($0)") }],
  ]
  for change in changes {
    let data = try JSONSerialization.data(
      withJSONObject: original.merging(change) { _, rhs in rhs })
    #expect(throws: CommandError.self) { try ToolApp.avatar.readCatalog(data) }
  }
  let padded = valid + Data(repeating: 32, count: 512 * 1024)
  #expect(throws: CommandError.self) { try ToolApp.avatar.readCatalog(padded) }
  #expect(try ToolApp.avatar.readCatalog(sampleCatalog([])).isEmpty)
}

@Test func invalidFieldListsAndUnsafeHelpTextCannotReachTheClient() throws {
  let changes: [Message] = [
    ["fields": ["seconds", "animate", "seconds"]], ["fields": ["seconds"]],
    ["description": "First\nFake command"], ["description": "Change\u{1B}[2J"],
    ["description": "Fake\u{202E} command"], ["description": String(repeating: "x", count: 1025)],
    ["fields": ["a b"], "properties": ["a b": ["type": "string"]]],
    ["endpoint": "/tmp/injected.sock"],
  ]
  for change in changes {
    let data = try sampleCatalog([sampleTool().merging(change) { _, rhs in rhs }])
    #expect(throws: CommandError.self) { try ToolApp.avatar.readCatalog(data) }
  }
}

@Test func schemasAreBoundedAndCannotResolveExternalReferences() throws {
  let deep = (0...20).reduce(["type": "string"] as Message) { child, _ in
    ["type": "array", "items": child]
  }
  let invalid: [Message] = [
    [:], ["type": "function"], ["type": "integer", "minimum": false],
    ["type": "string", "enum": ["fast", "fast"]],
    ["type": "integer", "minimum": 3, "maximum": 2],
    ["type": "boolean", "properties": [:]],
    ["type": "string", "minLength": 10, "maxLength": 5],
    ["type": "string", "items": ["type": "integer"]],
    ["type": "number", "maxItems": 5],
    [
      "type": "object", "properties": ["one": ["type": "string"], "two": ["type": "number"]],
      "required": ["one", "one"],
    ],
    ["type": "string", "enum": ["safe", "hidden\u{0}"]],
    ["type": "string", "pattern": String(repeating: "a", count: 300)],
    ["type": "object", "properties": ["file": ["$ref": "file:///private"]]],
    ["type": "object", "properties": ["deep": deep]],
    ["type": "object", "properties": [:], "required": ["missing"]],
  ]
  for schema in invalid {
    var tool = sampleTool()
    tool["properties"] = ["seconds": schema, "animate": ["type": "boolean"]]
    let data = try sampleCatalog([tool])
    #expect(throws: CommandError.self) { try ToolApp.avatar.readCatalog(data) }
  }
}

@Test(arguments: ToolApp.allCases)
func fieldDescriptionsAllowUpTo1024UTF8BytesWithoutControlCharacters(_ app: ToolApp) throws {
  let name = try #require(app.actions.first?.name)
  func read(_ description: String) throws -> [Action] {
    var tool = sampleTool(name)
    tool["properties"] = [
      "seconds": ["type": "number", "description": description], "animate": ["type": "boolean"],
    ]
    return try app.readCatalog(sampleCatalog([tool], app: app))
  }
  let limit = String(repeating: "ä", count: 512)
  #expect(try read(limit).map(\.name) == [name])
  for invalid in [limit + "a", "a\nb", "a\u{1B}b", "a\u{202E}b"] {
    #expect(throws: CommandError.self) { try read(invalid) }
  }
}
