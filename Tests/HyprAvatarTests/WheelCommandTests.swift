import Foundation
import HyprAvatarControl
import HyprIPC
import Testing

@testable import HyprAvatarApp
@testable import HyprMacKit

private let meals = ["Pizza", "Sushi", "Burger", "Salat", "Pasta"]

@MainActor private func placedWheel() throws -> RuntimeFixture {
  let fixture = try RuntimeFixture()
  let folder = URL(filePath: #filePath).deletingLastPathComponent()
    .appending(path: "../../Examples/avatar-addons/lucky-wheel").standardized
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
    let response = try await Task.detached {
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
    }.value
    return try Wire.decode(response)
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
  try fixture.runtime.execute(["avatar.deck.go", "first"])
  #expect(fixture.shown.last?.props.first?.calls["spin"]?.serial == 0)
}
