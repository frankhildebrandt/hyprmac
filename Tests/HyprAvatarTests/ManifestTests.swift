import HyprAvatarControl
import HyprIPC
import Testing

private let wheel = #"""
  {
    "format": 1, "id": "lucky-wheel", "name": "Lucky wheel", "kind": "prop", "main": "main.js",
    "prompt": "A wheel with eight fields for draws and quizzes.",
    "functions": {
      "spin": {
        "description": "Spin the wheel",
        "parameters": {
          "field": { "type": "integer", "minimum": 1, "maximum": 8, "default": 1 },
          "speed": { "type": "number", "default": 1.5 },
          "sound": { "type": "boolean", "default": false },
          "mood": { "type": "string", "enum": ["calm", "wild"], "default": "calm" }
        }
      }
    }
  }
  """#

private func manifest(replacing old: String, with new: String) throws -> AddonManifest {
  #expect(wheel.contains(old))
  return try AddonManifest(wheel.replacingOccurrences(of: old, with: new))
}

@Test func aManifestDeclaresItsFunctionsWithDefaults() throws {
  let manifest = try AddonManifest(wheel)
  #expect(manifest.id == "lucky-wheel" && manifest.kind == .prop && manifest.main == "main.js")
  #expect(
    manifest.functions["spin"]?.defaults == [
      "field": .number(1), "speed": .number(1.5), "sound": .bool(false), "mood": .text("calm"),
    ])
}

@Test(arguments: ["avatar", "room"])
func figuresAndRoomsDeclareFunctionsLikeProps(_ kind: String) throws {
  let manifest = try manifest(replacing: #""kind": "prop""#, with: #""kind": "\#(kind)""#)
  #expect(manifest.functions["spin"]?.defaults["field"] == .number(1))
}

@Test(arguments: [
  (#""format": 1"#, #""format": 2"#, "format"),
  (#""id": "lucky-wheel""#, #""id": "Lucky Wheel""#, "id"),
  (#""id": "lucky-wheel""#, #""id": "axo""#, "reserved"),
  (#""kind": "prop""#, #""kind": "tool""#, "kind"),
  (#""main": "main.js""#, #""main": "../main.js""#, "main"),
  (#""main": "main.js""#, #""main": "main.html""#, "main"),
  (#""name": "Lucky wheel", "#, "", "name"),
  (#""name": "Lucky wheel""#, #""name": "Lucky wheel", "author": "x""#, "author"),
  (#""prompt": "A wheel with eight fields for draws and quizzes.","#, "", "prompt"),
  (#""description": "Spin the wheel","#, "", "spin"),
  (#""spin": {"#, #""spin it": {"#, "spin it"),
  (#""maximum": 8, "default": 1"#, #""maximum": 8"#, "field"),
  (#""maximum": 8, "default": 1"#, #""maximum": 8, "default": 9"#, "field"),
  (#""type": "boolean", "default": false"#, #""type": "boolean", "default": 1"#, "sound"),
  (#""default": "calm""#, #""default": "angry""#, "mood"),
  (#""type": "number""#, #""type": "object""#, "speed"),
  (#""minimum": 1"#, #""minimum": "1""#, "minimum"),
  (#""enum": ["calm", "wild"]"#, #""enum": "calm""#, "enum"),
  (
    #""type": "boolean""#, #""type": "boolean", "description": 5"#, "description of parameter sound"
  ),
])
func aFaultyManifestNamesItsFault(_ change: (old: String, new: String, reason: String)) throws {
  let error = #expect(throws: CommandError.self) {
    try manifest(replacing: change.old, with: change.new)
  }
  #expect(error?.message.contains(change.reason) == true, "\(error?.message ?? "")")
}

/// Agents correct themselves only if the message says what would have been right.
@Test func aRefusedValueExplainsWhatIsExpected() throws {
  let spin = try #require(try AddonManifest(wheel).functions["spin"])
  for (values, hint) in [
    (#"{"field":9}"#, "field as an integer from 1 to 8"),
    (#"{"speed":"fast"}"#, "speed as a number"),
    (#"{"sound":1}"#, "sound as true or false"), (#"{"mood":"x"}"#, "mood as calm or wild"),
    (#"{"force":1}"#, "field, mood, sound, speed"),
  ] {
    let error = #expect(throws: CommandError.self) {
      try spin.values(values, keeping: spin.defaults)
    }
    #expect(error?.message.contains(hint) == true, "\(error?.message ?? "")")
  }
}

@Test func aRoomMayBringItsOwnLight() throws {
  let room =
    ##"{"format":1,"id":"loft","name":"Loft","kind":"room","main":"main.js","prompt":"A loft","scene":{"ambient":0.5}}"##
  #expect(try AddonManifest(room).light()?.ambient == 0.5)
  #expect(throws: CommandError.self) {
    try AddonManifest(room.replacingOccurrences(of: "0.5", with: "7"))
  }
}

@Test func aCallKeepsTheValuesThatItLeavesOut() throws {
  let spin = try #require(try AddonManifest(wheel).functions["spin"])
  let first = try spin.values(#"{"field":4,"mood":"wild"}"#, keeping: spin.defaults)
  #expect(first["field"] == .number(4) && first["speed"] == .number(1.5))
  #expect(try spin.values(#"{"field":5}"#, keeping: first)["mood"] == .text("wild"))
}

@Test(arguments: [
  #"{"field":9}"#, #"{"field":1.5}"#, #"{"field":true}"#, #"{"sound":1}"#, #"{"mood":"angry"}"#,
  #"{"force":1}"#, "[]", "",
])
func aCallOutsideTheDeclarationIsRefused(_ values: String) throws {
  let spin = try #require(try AddonManifest(wheel).functions["spin"])
  #expect(throws: CommandError.self) { try spin.values(values, keeping: spin.defaults) }
}

@Test(arguments: [
  ("prop", "{}", "space"), ("room", #"{"minX":1,"maxX":1}"#, "minX"),
  ("room", #"{"width":3}"#, "width"), ("room", #"{"cameraDistance":0}"#, "cameraDistance"),
  ("room", "3", "space"),
])
func aFaultySpaceNamesItsFault(_ kind: String, _ space: String, _ reason: String) {
  let error = #expect(throws: CommandError.self) {
    try AddonManifest(
      #"{"format":1,"id":"a","name":"a","kind":"\#(kind)","main":"a.js","prompt":"a","space":\#(space)}"#
    )
  }
  #expect(error?.message.contains(reason) == true, "\(error?.message ?? "")")
}

@Test(arguments: [#""dark""#, "0.5", "[]", "null"])
func aSceneOfARoomIsAnObject(_ scene: String) {
  let error = #expect(throws: CommandError.self) {
    try AddonManifest(
      #"{"format":1,"id":"a","name":"a","kind":"room","main":"a.js","prompt":"a","scene":\#(scene)}"#
    )
  }
  #expect(error?.message.contains("scene") == true, "\(error?.message ?? "")")
}

@Test func aSyntaxErrorInAManifestNamesItsLineAndAnOversizedOneItsLimit() {
  let error = #expect(throws: CommandError.self) {
    try AddonManifest("{\n  \"format\": 1,\n  \"id\" oops\n}")
  }
  #expect(error?.message.contains("line 3") == true, "\(error?.message ?? "")")
  let padding = String(repeating: " ", count: 65_536)
  let limit = #expect(throws: CommandError.self) { try AddonManifest(wheel + padding) }
  #expect(limit?.message.contains("64 KiB") == true)
}
