import Foundation
import HyprIPC
import Testing

@testable import HyprMacKit

@Test func voiceActionsAreTypedAndNeverAcceptRecordingDataOrCredentials() throws {
  for verb in ["status", "start", "stop", "cancel", "reload", "settings", "copy", "quit"] {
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
