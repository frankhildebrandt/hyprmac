import Foundation
import HyprIPC
import Testing

@testable import HyprMacKit

@Test func voiceActionsAreTypedAndNeverAcceptRecordingDataOrCredentials() throws {
  for verb in [
    "status", "start", "stop", "cancel", "reload", "settings", "dictionary", "chatgpt", "copy",
    "quit",
  ] {
    let name = "voice." + verb
    let request = try Client.request(["voice", verb])
    #expect(try Wire.decode(request)["method"] as? String == name)
    #expect(throws: CommandError.self) { try Client.request([name, "recording"]) }
    let mcp = """
      {"jsonrpc":"2.0","id":9,"method":"tools/call",
       "params":{"name":"voice_\(verb)","arguments":{}}}
      """
    var actions: [[String]] = []
    let reply = RPC.reply(mcp, mcp: true) { args in
      actions.append(args)
      return ["accepted": true]
    }
    #expect(reply?.contains("accepted") == true)
    let extra = mcp.replacingOccurrences(of: "{}", with: #"{"token":"private"}"#)
    let bad = RPC.reply(extra, mcp: true) {
      actions.append($0)
      return [:]
    }
    #expect(bad?.contains("-32602") == true)
    let desktop = RPC.reply(request, mcp: false) {
      actions.append($0)
      return [:]
    }
    #expect(desktop?.contains("-32601") == true)
    #expect(actions == [[name]])
  }
}

@Test func voiceStatusUsesItsOwnPrivateSocket() throws {
  let session = UUID()
  let directory = URL(fileURLWithPath: "/private/tmp/hyprvoice-\(session.uuidString)")
  defer { try? FileManager.default.removeItem(at: directory) }
  let server = try LocalServer(directory: directory) { line in
    Wire.reply(line, commands: VoiceCommand.actions) { _ in ["phase": "idle"] }
  }
  defer { server.stop() }
  for args in [["voice", "status"], ["voice.status"]] {
    let result = try Client.call(args, session: session)
    #expect(result as? [String: String] == ["phase": "idle"])
  }
  #expect(throws: CommandError.self) { try Client.call(["desktop.status"], session: session) }
}

@Test func voiceSettingsRequestsPreserveTypedCLIAndMCPArguments() throws {
  for (args, fields) in [
    (["preference", "model", "whisper-base"], ["setting": "model", "value": "whisper-base"]),
    (["download", "parakeet"], ["model": "parakeet"]),
    (["reset"], [:]), (["reset_usage"], [:]), (["cancel_download"], [:]),
  ] {
    let name = "voice." + args[0]
    let line = try Client.request(["voice"] + args)
    let request = try Wire.decode(line)
    #expect(request["method"] as? String == name)
    #expect(request["params"] as? [String: String] == fields)
    #expect(throws: CommandError.self) { try Client.request(["voice"] + args + ["private"]) }
    let call = try Wire.encode([
      "jsonrpc": "2.0", "id": 9, "method": "tools/call",
      "params": ["name": "voice_" + args[0], "arguments": fields] as Message,
    ])
    var actions = [[String]]()
    _ = RPC.reply(call, mcp: true) {
      actions.append($0)
      return ["confirmationRequired": true]
    }
    #expect(actions == [[name] + args.dropFirst()])
  }
}

@Test func voiceWordRequestsHaveIdenticalNamedArgumentsInCLIAndMCP() throws {
  let variants = #"["Hyper Voice","HyperVoice","Hyper-Voice"]"#
  let spelling = String(repeating: "🌊", count: 128)
  let longList = #"["\#(String(repeating: "界", count: 128))","Wave"]"#
  for (verb, values, fields) in [
    (
      "set", ["*", "HyprVoice", variants, "local"],
      ["target": "*", "spelling": "HyprVoice", "variants": variants, "sharing": "local"]
    ),
    (
      "remove", ["com.example.chat", "HyprVoice"],
      ["target": "com.example.chat", "spelling": "HyprVoice"]
    ),
    (
      "set", ["*", spelling, longList, "local"],
      ["target": "*", "spelling": spelling, "variants": longList, "sharing": "local"]
    ),
    ("favorite", ["*", spelling, "on"], ["target": "*", "spelling": spelling, "favorite": "on"]),
    ("favorite", ["*", "Code", "off"], ["target": "*", "spelling": "Code", "favorite": "off"]),
    ("remove", ["*", spelling], ["target": "*", "spelling": spelling]),
  ] {
    let name = "voice.word." + verb
    let cli = try Client.request(["voice", "word", verb] + values)
    #expect(try Wire.decode(cli)["method"] as? String == name)
    #expect(try Wire.decode(cli)["params"] as? [String: String] == fields)
    let mcp = try Wire.encode([
      "jsonrpc": "2.0", "id": 9, "method": "tools/call",
      "params": ["name": "voice_word_" + verb, "arguments": fields] as Message,
    ])
    var requests: [[String]] = []
    let reply = RPC.reply(mcp, mcp: true) {
      requests.append($0)
      return ["confirmationRequired": true]
    }
    #expect(requests == [[name] + values])
    #expect(reply?.contains("confirmationRequired") == true)
    #expect(reply?.contains("HyprVoice") == false)
  }
}

@Test func malformedWordRequestsNeverReachTheVoiceSocket() throws {
  for args in [
    ["voice.word.set", "*", "Name", "[]", "true"],
    ["voice.word.set", "*", "Name", "[]", "CLOUD"],
    ["voice.word.favorite", "*", "Name", "true"],
    ["voice.word.favorite", "*", "Name", "ON"],
    ["voice.word.favorite", "*", "Name"],
    ["voice.word.set", "com.*", "Name", "[]", "cloud"],
    ["voice.word.set", "mail", "Name", "not-json", "local"],
    ["voice.word.set", "mail", "Name", "[1]", "local"],
    ["voice.word.set", "mail", "Name", #"["line\nbreak"]"#, "local"],
    ["voice.word.set", "mail", "Name", "[]"],
    ["voice.word.remove", "mail", "  "],
    ["voice.word.remove", "*", String(repeating: "🌊", count: 129)],
    ["voice.word.set", "*", "Name", "[\"" + String(repeating: "界", count: 129) + "\"]", "local"],
    ["voice.word.set", "*", "Name", "[]" + String(repeating: " ", count: 1_048_576), "local"],
    ["voice.word.remove", "*", "Name", "unexpected"],
  ] {
    #expect(throws: CommandError.self) { _ = try Client.request(args) }
  }
  _ = try Client.request(["voice.word.set", "*", "Name", "[]", "cloud"])
}

@Test func dictionaryToolsAdvertiseSeparateSharingAndFavoriteOptions() throws {
  for (name, field, choices) in [
    ("voice.word.set", "sharing", ["local", "cloud"]),
    ("voice.word.favorite", "favorite", ["on", "off"]),
  ] {
    let command = try #require(Command.all.first { $0.name == name })
    let input = try #require(command.schema["inputSchema"] as? Message)
    let fields = try #require(input["properties"] as? Message)
    let option = try #require(fields[field] as? Message)
    #expect(option["enum"] as? [String] == choices)
    #expect((input["required"] as? [String])?.contains(field) == true)
    #expect(input["additionalProperties"] as? Bool == false)
  }
}

@Test func voiceContextHasItsOwnModesAcrossMCPAndCLI() throws {
  let command = try #require(Command.all.first { $0.name == "voice.context" })
  let input = try #require(command.schema["inputSchema"] as? Message)
  let fields = try #require(input["properties"] as? Message)
  let mode = try #require(fields["mode"] as? Message)
  let modes = ["off", "local", "cloud", "lua"]
  #expect(mode["enum"] as? [String] == modes)
  for choice in modes {
    let args = ["voice", "context", "com.example.chat", choice]
    let line = try Client.request(args)
    let params = ["bundle": "com.example.chat", "mode": choice]
    #expect(try Wire.decode(line)["params"] as? [String: String] == params)
    let request = try Wire.encode([
      "jsonrpc": "2.0", "id": 9, "method": "tools/call",
      "params": ["name": "voice_context", "arguments": params] as Message,
    ])
    var actions = [[String]]()
    _ = RPC.reply(request, mcp: true) {
      actions.append($0)
      return ["confirmationRequired": true]
    }
    #expect(actions == [["voice.context", "com.example.chat", choice]])
  }
  for (bundle, value) in [("*", "cloud"), ("team", "toggle"), ("app", "on"), ("app", "yes")] {
    #expect(throws: CommandError.self) { _ = try Client.request(["voice.context", bundle, value]) }
  }
}
