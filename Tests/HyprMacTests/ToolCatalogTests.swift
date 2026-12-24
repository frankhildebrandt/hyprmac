import Foundation
import HyprIPC
import Testing

@testable import HyprMacKit

@Test func terminalMetadataOmitsPrivateWindowRequestsEvenOnTheSharedSocket() throws {
  let request = #"{"jsonrpc":"2.0","id":9,"method":"tools/catalog"}"#
  let actions = ToolApp.terminal.actions + TerminalWindowCommand.actions
  let response = Wire.reply(request, commands: actions, app: .terminal) { _ in
    Issue.record("Discovery must not send a terminal command")
    return [:]
  }
  let reply = try Wire.decode(#require(response))
  let result = try #require(reply["result"] as? Message)
  let commands = try #require(result["commands"] as? [Message])
  let names = commands.compactMap { $0["name"] as? String }
  #expect(names.contains("terminal.copy"))
  #expect(!names.contains("app.new_terminal"))
  #expect(!names.contains("app.open_terminal_tool"))
  #expect(!names.contains("app.close_terminal"))
}

@Test func desktopAnswersCatalogRequestsWithoutExecutingAnAction() throws {
  let request = #"{"jsonrpc":"2.0","id":9,"method":"tools/catalog","params":{}}"#
  let response = RPC.reply(request, mcp: false) { _ in
    Issue.record("Discovery must not perform an action")
    return [:]
  }
  let reply = try Wire.decode(#require(response))
  #expect(reply["id"] as? Int == 9)
  let result = try #require(reply["result"] as? Message)
  #expect(try Data(Wire.encode(result).utf8) == ToolApp.desktop.catalog())
}

@Test(arguments: [
  ("HyprMac", "window.resize_step", "points", "integer"),
  ("HyprBrowser", "browser.tab.list", "offset", "integer"),
  ("HyprTerm", "terminal.view.set", "value", "string"),
  ("HyprVoice", "voice.update.automatic", "enabled", "boolean"),
])
func eachBuildExportsOnlyItsOwnPublicCommands(
  name: String, method: String, field: String, type: String
) throws {
  let app = try #require(ToolApp(rawValue: name))
  let catalog = try #require(try JSONSerialization.jsonObject(with: app.catalog()) as? Message)
  let suffix = name == "HyprTerm" ? ".experiment" : ""
  #expect(catalog["bundleIdentifier"] as? String == "de.frankhildebrandt." + name + suffix)
  let commands = try #require(catalog["commands"] as? [Message])
  let names = commands.compactMap { $0["name"] as? String }
  if name == "HyprMac" {
    #expect(names.contains("app.new_terminal"))
    #expect(!names.contains("terminal.copy"))
  } else {
    let domain = try #require(method.split(separator: ".").first)
    #expect(names.allSatisfy { $0.hasPrefix(domain + ".") })
  }
  let command = try #require(commands.first { $0["name"] as? String == method })
  let properties = try #require(command["properties"] as? [String: Message])
  #expect(properties[field]?["type"] as? String == type)
}

@Test func avatarCatalogPublishesItsOwnToolsWithOrderedSchemaFields() throws {
  let data = try ToolApp.avatar.catalog()
  let catalog = try #require(try JSONSerialization.jsonObject(with: data) as? Message)
  #expect(catalog["version"] as? Int == 1)
  #expect(catalog["bundleIdentifier"] as? String == "de.frankhildebrandt.HyprAvatar")
  let commands = try #require(catalog["commands"] as? [Message])
  #expect(commands.count == 42)
  #expect(commands.allSatisfy { ($0["name"] as? String)?.hasPrefix("avatar.") == true })
  let call = try #require(commands.first { $0["name"] as? String == "avatar.prop.call" })
  #expect(call["fields"] as? [String] == ["prop", "function", "values"])
  #expect((call["description"] as? String)?.contains("function") == true)
  let properties = try #require(call["properties"] as? [String: Message])
  #expect(properties["values"]?["type"] as? String == "object")
  #expect(properties["prop"]?["type"] as? String == "string")
}
