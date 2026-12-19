import Foundation
import HyprIPC
import Testing

@testable import HyprMacKit

@Test func viewSectionsCanBeOpenedFromCLIAndMCP() throws {
  for tab in ["background", "colors", "font"] {
    let line = try Client.request(["terminal", "view", "open", tab])
    let json = try Wire.decode(line)
    #expect(json["method"] as? String == "terminal.view.open")
    #expect(json["params"] as? [String: String] == ["section": tab])
    let request = """
      {"jsonrpc":"2.0","id":9,"method":"tools/call",
       "params":{"name":"terminal_view_open","arguments":{"section":"\(tab)"}}}
      """
    var actions: [[String]] = []
    let reply = RPC.reply(request, mcp: true) {
      actions.append($0)
      return ["accepted": true]
    }
    #expect(reply?.contains("accepted") == true)
    #expect(actions == [["terminal.view.open", tab]])
  }
  #expect(throws: CommandError.self) { try Client.request(["terminal.view.open", "window"]) }
}

@Test func onlyValidatedAppearanceSettingsReachTheTerminal() throws {
  for (key, value) in [
    ("background_shader", "hot-pink-clouds"), ("background_opacity", "0.8"),
    ("background_shader_opacity", "0.6"), ("font_family", "Menlo"), ("font_size", "20"),
    ("foreground_color", "#deadBE"), ("cursor_color", "auto"), ("background_color", "#112233"),
  ] {
    let line = try Client.request(["terminal", "view", "set", key, value])
    let json = try Wire.decode(line)
    #expect(json["method"] as? String == "terminal.view.set")
    #expect(json["params"] as? [String: String] == ["key": key, "value": value])
  }
  for (key, value) in [
    ("shell", "zsh"), ("background_opacity", "nan"), ("font_size", "7"),
    ("font_family", "foo\nbar"), ("background_shader_opacity", "1.2"),
    ("foreground_color", "#fff"), ("background_color", "auto"), ("cursor_color", "red"),
  ] {
    #expect(throws: CommandError.self) { try Client.request(["terminal.view.set", key, value]) }
  }
  let reset = try Wire.decode(Client.request(["terminal", "view", "reset"]))
  #expect(reset["method"] as? String == "terminal.view.reset")
  #expect(throws: CommandError.self) { try Client.request(["terminal.view.reset", "all"]) }
}

@Test func explicitlySavingAndReloadingViewDefaultsAreSeparateFromChangingThisWindow() throws {
  for verb in ["save", "restore"] {
    let line = try Client.request(["terminal", "view", verb])
    #expect(try Wire.decode(line)["method"] as? String == "terminal.view." + verb)
    #expect(throws: CommandError.self) { try Client.request(["terminal.view." + verb, "all"]) }
  }
}

@Test func shaderControlsHaveNamedArgumentsAndRejectNonFiniteValues() throws {
  let command = ["terminal", "view", "shader", "hot-pink-clouds", "speed"]
  let line = try Wire.decode(Client.request(command + ["0.25"]))
  #expect(line["method"] as? String == "terminal.view.shader")
  #expect(
    line["params"] as? [String: String] == [
      "shader": "hot-pink-clouds", "parameter": "speed", "value": "0.25",
    ])
  for value in ["nan", "inf", "one", ""] {
    #expect(throws: CommandError.self) { try Client.request(command + [value]) }
  }
  #expect(throws: CommandError.self) {
    try Client.request(["terminal.view.shader", "water", "foo.bar", "1"])
  }
}
