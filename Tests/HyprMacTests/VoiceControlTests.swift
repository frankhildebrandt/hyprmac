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
    #expect(try mcpCall("voice_" + verb).args == [[name]])
    let extra = try mcpCall("voice_" + verb, ["token": "private"])
    #expect(extra.args.isEmpty && extra.error == -32602)
    let desktop = try Dispatched(request, mcp: false)
    #expect(desktop.args.isEmpty && desktop.error == -32601)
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
    #expect(try mcpCall("voice_" + args[0], fields).args == [[name] + args.dropFirst()])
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
    let call = try mcpCall("voice_word_" + verb, fields)
    #expect(call.args == [[name] + values])
    #expect(call.reply.contains("accepted"))
    #expect(!call.reply.contains("HyprVoice"))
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
    let input = try command.field()
    #expect(try command.field(field)["enum"] as? [String] == choices)
    #expect((input["required"] as? [String])?.contains(field) == true)
    #expect(input["additionalProperties"] as? Bool == false)
  }
}

@Test func voiceContextHasItsOwnModesAcrossMCPAndCLI() throws {
  let command = try #require(Command.all.first { $0.name == "voice.context" })
  let modes = ["off", "local", "cloud", "lua"]
  #expect(try command.field("mode")["enum"] as? [String] == modes)
  for choice in modes {
    let args = ["voice", "context", "com.example.chat", choice]
    let line = try Client.request(args)
    let params = ["bundle": "com.example.chat", "mode": choice]
    #expect(try Wire.decode(line)["params"] as? [String: String] == params)
    let call = try mcpCall("voice_context", params)
    #expect(call.args == [["voice.context", "com.example.chat", choice]])
  }
  for (bundle, value) in [("*", "cloud"), ("team", "toggle"), ("app", "on"), ("app", "yes")] {
    #expect(throws: CommandError.self) { _ = try Client.request(["voice.context", bundle, value]) }
  }
}
