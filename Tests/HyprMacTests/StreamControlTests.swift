import CoreGraphics
import Testing

@testable import HyprMacKit

@Test func streamCaptureRequiresAnExplicitBundle() throws {
  #expect(Settings().streamApps.isEmpty)
  let config = try Settings.load(
    """
    stream("com.example.editor")
    stream("com.example.chat")
    stream("com.example.editor")
    """)
  #expect(config.streamApps == ["com.example.chat", "com.example.editor"])
}

@Test(arguments: ["", "*", "com.example.*", " "])
func anAppSelectionRequiresAnExactBundle(_ bundle: String) {
  for option in ["stream", "live_resize"] {
    #expect(throws: CommandError.self) { try Settings.load("\(option)('\(bundle)')") }
  }
}

@Test func clientsCanToggleOneStreamUsingTheSameValidatedCommand() throws {
  let cli = try Client.request(["animation", "stream", "com.example.chat", "true"])
  #expect(
    try Dispatched(cli, mcp: false).args == [["animation.stream", "com.example.chat", "true"]])
  let call = try mcpCall("animation_stream", ["bundle": "com.example.chat", "enabled": false])
  #expect(call.args == [["animation.stream", "com.example.chat", "false"]])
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
  let config = try Settings.load(
    "stream('org.app') stream('org.app.beta') live_resize('org.app')")
  #expect(!config.streams("tile", bundle: "org.app", in: d))
  #expect(config.streams("tile", bundle: "org.app.beta", in: d))
}

@Test func bothControlTransportsCanChangeLiveResizeForAnExactBundle() throws {
  let cli = try Client.request(["animation", "live_resize", "org.app", "true"])
  #expect(try Dispatched(cli, mcp: false).args == [["animation.live_resize", "org.app", "true"]])
  let call = try mcpCall("animation_live_resize", ["enabled": false, "bundle": "org.app"])
  #expect(call.args == [["animation.live_resize", "org.app", "false"]])
  #expect(throws: CommandError.self) {
    try Client.request(["animation", "live_resize", "*", "true"])
  }
}
