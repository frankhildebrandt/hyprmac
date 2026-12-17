import Foundation
import Testing

@testable import HyprMacKit

@Test func streamCaptureRequiresAnExplicitBundleAndResetsOnReload() throws {
  let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
  defer { try? FileManager.default.removeItem(at: url) }
  var config = Settings()
  #expect(config.streamApps.isEmpty)
  try """
  stream("com.example.editor")
  stream("com.example.chat")
  stream("com.example.editor")
  """.write(to: url, atomically: true, encoding: .utf8)
  try config.reload(url)
  #expect(config.streamApps == ["com.example.chat", "com.example.editor"])
  try "option('gap', 6)".write(to: url, atomically: true, encoding: .utf8)
  try config.reload(url)
  #expect(config.streamApps.isEmpty)
}

@Test(arguments: ["", "*", "com.example.*", " "])
func invalidStreamSelectionCannotWidenOrReplaceTheCurrentSelection(_ bundle: String) throws {
  let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
  defer { try? FileManager.default.removeItem(at: url) }
  var config = Settings()
  config.streamApps = ["com.example.only"]
  try "stream('\(bundle)')".write(to: url, atomically: true, encoding: .utf8)
  #expect(throws: CommandError.self) { try config.reload(url) }
  #expect(config.streamApps == ["com.example.only"])
}

@Test func clientsCanToggleOneStreamUsingTheSameValidatedCommand() throws {
  let cli = try Client.request(["animation", "stream", "com.example.chat", "true"])
  let mcp = """
    {"jsonrpc":"2.0","id":7,"method":"tools/call","params":{
      "name":"animation_stream","arguments":{"bundle":"com.example.chat","enabled":false}}}
    """
  var calls = [[String]]()
  for (request, adapter) in [(cli, false), (mcp, true)] {
    let reply = RPC.reply(request, mcp: adapter) { args in
      calls.append(args)
      return ["accepted": true]
    }
    #expect(reply?.contains("result") == true)
  }
  #expect(
    calls == [
      ["animation.stream", "com.example.chat", "true"],
      ["animation.stream", "com.example.chat", "false"],
    ])
  #expect(throws: CommandError.self) { try Client.request(["animation.stream", "*", "true"]) }
  #expect(throws: CommandError.self) {
    try Client.request(["animation.stream", "com.example", "on"])
  }
}

@Test func streamingIsLimitedToSelectedVisibleTiles() throws {
  var desktop = Desktop()
  desktop.connect(["display": CGRect(x: 0, y: 0, width: 1200, height: 900)])
  desktop.add("tile", on: "display")
  desktop.add("free", on: "display")
  desktop.add("hidden", on: "display")
  try desktop.execute(["window.set_floating", "free", "true"])
  try desktop.execute(["window.move", "hidden", "away"])
  var config = Settings()
  config.streamApps = ["com.example.chat"]
  #expect(config.streams("tile", bundle: "com.example.chat", in: desktop))
  #expect(!config.streams("tile", bundle: "com.example.chat.beta", in: desktop))
  #expect(!config.streams("free", bundle: "com.example.chat", in: desktop))
  #expect(!config.streams("hidden", bundle: "com.example.chat", in: desktop))
}

@Test func disabledAnimationsDoNotKeepAStreamWarm() {
  var desktop = Desktop()
  desktop.connect(["display": CGRect(x: 0, y: 0, width: 1200, height: 900)])
  desktop.add("tile", on: "display")
  var config = Settings()
  config.streamApps = ["com.example.chat"]
  config.animation = .correction
  #expect(!config.streams("tile", bundle: "com.example.chat", in: desktop))
}

@Test func screenAccessSettingsAreOfferedOnlyWhenASelectedAppNeedsAccess() throws {
  let desktop = Desktop()
  let action = ["app.screen_permissions"]
  let normal = MenuActions.entries(desktop: desktop, enabled: true, trusted: true)
  let denied = MenuActions.entries(
    desktop: desktop, enabled: true, trusted: true, needsScreenAccess: true)
  #expect(!normal.contains { $0.args == action })
  #expect(denied.contains { $0.args == action })
  let command = try Command.parse(action)
  #expect(command.tool == "app_screen_permissions")
  #expect(try Client.request(["app", "screen_permissions"]) == Client.request(action))
}

@Test func explicitLiveResizeTakesPrecedenceOverCaptureForExactlyOneApp() throws {
  var d = Desktop()
  d.connect(["main": CGRect(x: 0, y: 0, width: 1400, height: 800)])
  d.add("tile", on: "main")
  let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
  defer { try? FileManager.default.removeItem(at: url) }
  var config = Settings()
  try "stream('org.app') stream('org.app.beta') live_resize('org.app')".write(
    to: url, atomically: true, encoding: .utf8)
  try config.reload(url)
  #expect(!config.streams("tile", bundle: "org.app", in: d))
  #expect(config.streams("tile", bundle: "org.app.beta", in: d))
  try "live_resize('*')".write(to: url, atomically: true, encoding: .utf8)
  #expect(throws: CommandError.self) { try config.reload(url) }
  #expect(!config.streams("tile", bundle: "org.app", in: d))
}

@Test func bothControlTransportsCanChangeLiveResizeForAnExactBundle() throws {
  let cli = try Client.request(["animation", "live_resize", "org.app", "true"])
  let mcp = """
    {"jsonrpc":"2.0","id":1,"method":"tools/call","params":{
    "name":"animation_live_resize","arguments":{"enabled":false,"bundle":"org.app"}}}
    """
  for (request, viaMCP) in [(cli, false), (mcp, true)] {
    var call: [String] = []
    _ = RPC.reply(request, mcp: viaMCP) { args in
      call = args
      return [:]
    }
    #expect(call == ["animation.live_resize", "org.app", String(!viaMCP)])
  }
  #expect(throws: CommandError.self) {
    try Client.request(["animation", "live_resize", "*", "true"])
  }
}
