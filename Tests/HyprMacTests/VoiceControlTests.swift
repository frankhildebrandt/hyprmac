import Foundation
import HyprIPC
import Testing

@testable import HyprMacKit

@Test func voiceActionsAreTypedAndNeverAcceptRecordingDataOrCredentials() throws {
  for verb in [
    "status", "start", "stop", "cancel", "reload", "settings", "chatgpt", "copy", "quit",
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
    (["reset"], [:]), (["cancel_download"], [:]),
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
