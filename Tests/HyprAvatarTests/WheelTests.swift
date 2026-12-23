import Foundation
import HyprAvatarControl
import HyprIPC
import Testing

@testable import HyprAvatarApp

private let folder = URL(filePath: #filePath).deletingLastPathComponent()
  .appending(path: "../../Examples/avatar-addons/lucky-wheel").standardized

private func wheel() throws -> Addon {
  let json = try String(contentsOf: folder.appending(path: "addon.json"), encoding: .utf8)
  return Addon(manifest: try AddonManifest(json), revision: 1)
}

private let lunch = "Pizza\nSushi\nBurger\nSalat\nPasta"

@Test func onlyAPropWithTheWheelContractCanOptIn() throws {
  let json = try String(contentsOf: folder.appending(path: "addon.json"), encoding: .utf8)
  let manifest = try Wire.decode(json)
  for (key, value) in [("kind", "room"), ("behavior", "unknown")] {
    var changed = manifest
    changed[key] = value
    #expect(throws: CommandError.self) { try AddonManifest(Wire.encode(changed)) }
  }
  for key in ["fill", "spin", "draw"] {
    var functions = try #require(manifest["functions"] as? Message)
    functions[key] = nil
    var changed = manifest
    changed["functions"] = functions
    let error = #expect(throws: CommandError.self) { try AddonManifest(Wire.encode(changed)) }
    #expect(error?.message.contains(key) == true)
  }
}

@Test(arguments: [
  (#""entries": {"#, #""line": {"#, "fill"),
  (#""1\n2\n3\n4\n5\n6\n7\n8""#, #""one""#, "entries"),
  (#""maximum": 12"#, #""maximum": 8"#, "field"),
  (#""default": 1 }"#, #""default": 2 }"#, "field"),
  (#""draw": {"#, #""draw": {"parameters":{"field":{"type":"integer","default":1}},"#, "draw"),
])
func anIncompatibleWheelDeclarationNamesTheFault(_ old: String, _ new: String, _ hint: String)
  throws
{
  let json = try String(contentsOf: folder.appending(path: "addon.json"), encoding: .utf8)
  let error = #expect(throws: CommandError.self) {
    try AddonManifest(json.replacingOccurrences(of: old, with: new))
  }
  #expect(error?.message.contains(hint) == true)
}

@Test(arguments: [
  ("", "2 to 12"), ("Pizza", "2 to 12"),
  ((1...13).map(String.init).joined(separator: "\n"), "2 to 12"),
  ("Pizza\n\nSushi", "line 2"), (" \t\nSushi", "line 1"), ("Pizza\nSushi\n", "line 3"),
  ("Pizza\n1234567890123", "12 characters"),
])
func invalidEntriesExplainTheProblemAndLeaveTheWheelIntact(_ text: String, _ hint: String) throws {
  let addon = try wheel()
  var prop = Prop(id: "lunch", addon: addon)
  try prop.call("fill", Wire.encode(["entries": lunch]), of: addon)
  let before = prop
  let error = #expect(throws: CommandError.self) {
    try prop.call("fill", Wire.encode(["entries": text]), of: addon)
  }
  #expect(error?.message.contains(hint) == true, "\(error?.message ?? "")")
  #expect(prop == before)
}

@Test func aRefillKeepsWholeEmojiAndUsesOneLinePerFieldOnTheStage() throws {
  let addon = try wheel()
  var prop = Prop(id: "lunch", addon: addon)
  let row = String(repeating: "👩🏽‍💻", count: 12)
  for text in [lunch, " \t🍕  \r\n\(row) ", "🍕\r\(row)"] {
    try prop.call("fill", Wire.encode(["entries": text]), of: addon)
  }
  let fill = try #require(prop.calls["fill"])
  #expect(fill.serial == 3)
  #expect(fill.values["entries"] == .text("🍕\n" + row))
  #expect(fill.previous == fill.values)
}

@Test func fillRequiresVisibleEntriesWithinTheOriginalByteLimit() throws {
  let addon = try wheel()
  var prop = Prop(id: "lunch", addon: addon)
  let row = "👩🏽‍💻👩🏽‍💻👩🏽‍💻🍕"
  let text = Array(repeating: row, count: 10).joined(separator: "\n") + "x"
  #expect(text.utf8.count == 500)
  try prop.call("fill", Wire.encode(["entries": text]), of: addon)
  let before = prop
  for (input, reason) in [
    ("{}", "entries"), (#"{"entries":7}"#, "entries"), (#"{"entries":"A\n\u200b"}"#, "line 2"),
    (try Wire.encode(["entries": text + " "]), "500 bytes"),
  ] {
    let error = #expect(throws: CommandError.self) { try prop.call("fill", input, of: addon) }
    #expect(error?.message.contains(reason) == true, "\(input)")
    #expect(prop == before)
  }
}
