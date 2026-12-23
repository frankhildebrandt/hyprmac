import Foundation
import HyprAvatarControl
import HyprIPC
import Testing

@testable import HyprAvatarApp
@testable import HyprMacKit

private let meals = ["Pizza", "Sushi", "Burger", "Salat", "Pasta"]

@MainActor private func placedWheel() throws -> RuntimeFixture {
  let fixture = try RuntimeFixture()
  let folder = WheelShow.folder
  try fixture.runtime.start()
  try fixture.runtime.execute(["avatar.addon.install", folder.path])
  try #require(fixture.questions.first).answer(true)
  try fixture.runtime.execute(["avatar.prop.set", #"{"id":"lunch","addon":"lucky-wheel"}"#])
  return fixture
}

/// The real CLI and MCP adapters connect to the private socket of the test session.
private enum Adapter: CaseIterable, Sendable {
  case cli, mcp

  @MainActor func call(_ function: String, _ values: Message, on fixture: RuntimeFixture)
    async throws -> Message
  {
    let session = try #require(fixture.environment.session)
    let json = try Wire.encode(values)
    let response: String = try await withCheckedThrowingContinuation { continuation in
      DispatchQueue(label: "HyprAvatarTests.socket").async {
        continuation.resume(with: Result { try reply(function, json, session: session) })
      }
    }
    return try Wire.decode(response)
  }

  /// The client blocks while the server needs the cooperative pool to send its reply.
  private func reply(_ function: String, _ json: String, session: UUID) throws -> String {
    switch self {
    case .cli:
      let args = ["avatar", "prop", "call", "lunch", function, json]
      return try Wire.encode(Client.call(args, session: session))
    case .mcp:
      let args: Message = [
        "prop": "lunch", "function": function, "values": try Wire.decode(json),
      ]
      let params: Message = ["name": "avatar_prop_call", "arguments": args]
      let request = try Wire.encode([
        "jsonrpc": "2.0", "id": 1, "method": "tools/call", "params": params,
      ])
      let reply = RPC.reply(request, mcp: true) { try Client.call($0, session: session) }
      let body = try Wire.decode(#require(reply))
      if let message = (body["error"] as? Message)?["message"] as? String {
        throw CommandError(message)
      }
      let content = (body["result"] as? Message)?["content"] as? [Message]
      return try #require(content?.first?["text"] as? String)
    }
  }
}

@MainActor @Test(arguments: Adapter.allCases)
private func theDrawReplyAndTheWheelAgreeOnLunch(_ adapter: Adapter) async throws {
  let fixture = try placedWheel()
  defer { fixture.close() }
  _ = try await adapter.call("fill", ["entries": meals.joined(separator: "\n")], on: fixture)
  let reply = try await adapter.call("draw", [:], on: fixture)
  #expect(reply["accepted"] as? Bool == true)
  let field = try #require(reply["field"] as? Int)
  try #require((1...5).contains(field))
  #expect(reply["text"] as? String == meals[field - 1])
  let spin = try #require(fixture.shown.last?.props.first?.calls["spin"])
  #expect(spin.serial == 1 && spin.values["field"] == .number(Double(field)))
}

@MainActor @Test func aSlideMustNameItsTargetInsteadOfDrawingOnEveryReplay() throws {
  let fixture = try placedWheel()
  defer { fixture.close() }
  let deck = #"""
    {"slides":[
      {"card":{"title":"First"},"commands":[["avatar.prop.call","lunch","draw",{}]]},
      {"card":{"title":"Next"},"commands":[["avatar.prop.call","lunch","spin",{"field":3}]]}
    ]}
    """#
  let result = try fixture.runtime.execute(["avatar.deck.open", deck])
  let problems = try #require(result["problems"] as? [String])
  #expect(problems.count == 1 && problems[0].contains("draw") && problems[0].contains("spin"))
  #expect(fixture.shown.last?.props.first?.calls["draw"]?.serial == 0)
  try fixture.runtime.execute(["avatar.deck.go", "next"])
  #expect(fixture.shown.last?.props.first?.calls["spin"]?.values["field"] == .number(3))
  let busy = #expect(throws: CommandError.self) {
    try fixture.runtime.execute(["avatar.prop.call", "lunch", "draw", "{}"])
  }
  #expect(busy?.message.contains("busy") == true)
  try fixture.runtime.execute(["avatar.deck.go", "first"])
  #expect(fixture.shown.last?.props.first?.calls["spin"]?.serial == 0)
}

@MainActor @Test func statusReportsAnAutoplayConflictOnlyForTheCurrentTalk() throws {
  let fixture = try placedWheel()
  defer { fixture.close() }
  let deck = #"""
    {"autoplay":true,"seconds":60,"slides":[
      {"card":{"title":"First"}},
      {"card":{"title":"Next"},"commands":[["avatar.prop.call","lunch","fill",{"entries":"A\nB"}]]}
    ]}
    """#
  let runtime = fixture.runtime
  #expect(try runtime.execute(["avatar.deck.open", deck])["problems"] == nil)
  try runtime.execute(["avatar.prop.call", "lunch", "draw", "{}"])
  let winner = fixture.shown.last?.props.first?.calls["spin"]
  let director = try #require(runtime.director)
  director.playOn()
  let status = try runtime.execute(["avatar.status"])
  let issues = try #require(status["problems"] as? [String])
  #expect(issues.count == 1 && issues[0].hasPrefix("In slide 2:") && issues[0].contains("busy"))
  #expect(fixture.shown.last?.props.first?.calls["spin"] == winner)
  try runtime.execute(["avatar.deck.open", deck])
  #expect(try runtime.execute(["avatar.status"])["problems"] == nil)
  director.playOn()
  #expect(try runtime.execute(["avatar.status"])["problems"] as? [String] == issues)
  try runtime.execute(["avatar.deck.close"])
  #expect(try runtime.execute(["avatar.status"])["problems"] == nil)
}

@MainActor @Test(arguments: Adapter.allCases)
private func aTargetedSpinRejectsChangesUntilItStopsButKeepsItsLights(_ adapter: Adapter)
  async throws
{
  let fixture = try placedWheel()
  defer { fixture.close() }
  let entries: Message = ["entries": meals.joined(separator: "\n")]
  _ = try await adapter.call("fill", entries, on: fixture)
  func refused(_ function: String, _ values: Message, _ hint: String) async {
    let frames = fixture.shown.count
    let error = await #expect(throws: CommandError.self) {
      _ = try await adapter.call(function, values, on: fixture)
    }
    #expect(error?.message.contains(hint) == true, "\(error?.message ?? "")")
    #expect(fixture.shown.count == frames)
  }
  await refused("fill", ["entries": "Sushi\n \nPasta"], "line 2")
  await refused("spin", ["field": 6], "1 to 5")
  _ = try await adapter.call("spin", ["field": 3, "turns": 2], on: fixture)
  await refused("fill", ["entries": "🍜\n🥦"], "busy")
  await refused("draw", [:], "busy")
  await refused("spin", ["field": 4], "busy")
  _ = try await adapter.call("light", ["on": true], on: fixture)
  let calls = try #require(fixture.shown.last?.props.first?.calls)
  #expect(calls["light"]?.values["on"] == .bool(true))
  #expect(calls["spin"]?.values == ["field": .number(3), "turns": .number(2)])
  #expect(calls["fill"]?.values["entries"] == .text(meals.joined(separator: "\n")))
}
