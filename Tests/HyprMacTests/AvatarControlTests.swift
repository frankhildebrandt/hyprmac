import Foundation
import HyprAvatarControl
import HyprIPC
import Testing

@testable import HyprMacKit

@Test func anAgentAndTheCommandLineSendTheSameScene() throws {
  let scene = #"{"ambient":0.5,"spots":[{"id":"key"}]}"#
  let call = try mcpCall("avatar_scene_set", ["scene": Wire.decode(scene)])
  #expect(call.args == [["avatar.scene.set", scene]])
  #expect(
    try Client.request(["avatar", "scene", "set", scene])
      == Client.request(#require(call.args.first)))
}

@Test func aSceneMayBeLongerThanAnOrdinaryArgument() throws {
  let spots = ["a", "b", "c"].map {
    ##"{"id":"\##($0)","x":1,"y":2,"z":3,"targetX":0,"targetY":1,"targetZ":0,"color":"#ffffff"}"##
  }
  let scene = #"{"spots":[\#(spots.joined(separator: ","))]}"#
  #expect(scene.utf8.count > 256)
  #expect(try Command.parse(["avatar.scene.set", scene]).name == "avatar.scene.set")
}

@Test func theSceneToolDescribesItsStructureAndLimits() throws {
  let command = try #require(Command.all.first { $0.name == "avatar.scene.set" })
  let fields = try #require(command.field("scene")["properties"] as? Object)
  #expect(Set(fields.keys) == ["ambient", "backdrop", "spots", "removeSpots", "duration"])
  #expect((fields["ambient"] as? Object)?["maximum"] as? Double == 1.5)
}

@Test func ordinaryCommandsStillRejectObjects() {
  let request =
    #"{"jsonrpc":"2.0","id":1,"method":"desktop.enable","params":{"enabled":{"value":true}}}"#
  let reply = RPC.reply(request, mcp: false) { _ in [:] }
  #expect(reply?.contains("Invalid value") == true)
}

@Test func theLuaConfigurationChecksAvatarBindingsWhileLoading() throws {
  let settings = try Settings.load(#"bind("ctrl+alt+a", "avatar.gesture", "wave")"#)
  #expect(settings.bindings["ctrl+alt+a"] == ["avatar.gesture", "wave"])
  #expect(throws: CommandError.self) {
    try Settings.load(#"bind("ctrl+alt+a", "avatar.gesture", "fly")"#)
  }
}

@MainActor @Test func onlyActivationStartsHyprAvatar() async throws {
  let session = UUID()
  let directory = Endpoint.avatar.directory(session: session)
  defer { try? FileManager.default.removeItem(at: directory) }
  var server: LocalServer?
  defer { server?.stop() }
  var launches = 0
  func startTestServer() async throws {
    launches += 1
    server = try LocalServer(directory: directory) { line in
      Wire.reply(line, commands: Command.all) { _ in ["accepted": true] }
    }
  }
  await #expect(throws: CommandError.self) {
    try await AppBinding.send(
      ["avatar.gesture", "wave"], session: session, launch: startTestServer)
  }
  #expect(launches == 0)
  for _ in 1...2 {
    try await AppBinding.send(["avatar.activate"], session: session, launch: startTestServer)
  }
  #expect(launches == 1)
}

@Test func theServerTellsTheModelThatPropsExistAndWhereToFindThem() throws {
  let request = #"{"jsonrpc":"2.0","id":1,"method":"initialize","params":{}}"#
  let reply = try Wire.decode(#require(RPC.reply(request, mcp: true) { _ in [:] }))
  let instructions = try #require((reply["result"] as? Object)?["instructions"] as? String)
  for tool in [
    "avatar_prop_list", "avatar_prop_set", "avatar_prop_call", "avatar_display_set",
    "avatar_notice_set", "avatar_deck_open", "avatar_say",
    "avatar_addon_list", "avatar_addon_call", "avatar_film_export", "avatar_use",
    "avatar_status", "avatar_scene_reset",
  ] {
    #expect(instructions.contains(tool))
    #expect(Command.all.contains { $0.tool == tool })
  }
  #expect(instructions.contains("Read the status of an app before you change it."))
  #expect(instructions.contains("writable board"))
  #expect(instructions.contains("available formats"))
  for format in ["lists", "KPIs", "charts", "flowcharts", "project plans", "tables", "images"] {
    #expect(instructions.contains(" \(format)"))
  }
  #expect(instructions.contains("talk as an MP4"))
  #expect(instructions.contains("slides as a PDF"))
  #expect(instructions.contains("talk with an optional company design"))
  #expect(instructions.contains("hologram"))
  #expect(instructions.utf8.count < 1000)
}

@Test func aToolNamesOtherToolsAsAnAgentCallsThem() throws {
  let deck = try #require(Command.all.first { $0.name == "avatar.deck.open" })
  #expect(deck.description.contains("avatar.deck.go turns"))
  let description = try #require(deck.schema["description"] as? String)
  #expect(description.contains("avatar_deck_go turns"))
  for command in Command.all {
    let text = try #require(command.schema["description"] as? String)
    #expect(!Command.all.contains { text.contains($0.name) }, "\(command.name)")
  }
}

@Test func theDisplayAndDeckToolsExplainEachProjectionAndSlideTransition() throws {
  for (name, field) in [("avatar.display.set", "display"), ("avatar.deck.open", "deck")] {
    let command = try #require(Command.all.first { $0.name == name })
    for (key, values) in [
      "projection": ["unfold", "scan", "tiles", "line"],
      "transition": ["dissolve", "wipe", "slide", "cut"],
    ] {
      let choice = try command.field(field, key)
      #expect(choice["enum"] as? [String] == values)
      let help = try #require(choice["description"] as? String)
      for value in values { #expect(help.contains(value)) }
    }
  }
}

@Test func anAgentAndTheCommandLineSendTheSameProjection() throws {
  let display = #"{"card":{"title":"Hi"},"projection":"scan","transition":"wipe"}"#
  let call = try mcpCall("avatar_display_set", ["display": Wire.decode(display)])
  #expect(call.args == [["avatar.display.set", display]])
  #expect(
    try Client.request(["avatar", "display", "set", display])
      == Client.request(#require(call.args.first)))
}

@Test(arguments: Card.Chart.Kind.allCases)
func anAgentLearnsWhichChartFitsItsQuestion(_ kind: Card.Chart.Kind) throws {
  let command = try #require(Command.all.first { $0.name == "avatar.display.set" })
  let schema = try command.field("display", "card", "chart", "kind")
  let help = try #require(schema["description"] as? String)
  #expect(help.contains("\(kind.rawValue) (up to \(kind.limit) "), "\(help)")
}

/// One longer text and a client rejects the tools of the whole app.
@Test func aCatalogOfToolsAcceptsEveryText() {
  func texts(_ value: Any) -> [String] {
    if let list = value as? [Any] { return list.flatMap(texts) }
    guard let fields = value as? Object else { return [] }
    return fields.flatMap { key, value in
      key == "description" ? (value as? String).map { [$0] } ?? texts(value) : texts(value)
    }
  }
  let found = Command.all.filter { $0.name.hasPrefix("avatar.") }.flatMap { texts($0.schema) }
  #expect(found.count > 100)
  for text in found {
    #expect(1...1024 ~= text.utf8.count, "\(text)")
    #expect(text.rangeOfCharacter(from: .controlCharacters.union(.newlines)) == nil, "\(text)")
  }
}
