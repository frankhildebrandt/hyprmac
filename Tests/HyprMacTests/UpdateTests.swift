import AppKit
import HyprConfig
import HyprIPC
import Testing

@testable import HyprMacKit

@MainActor private final class UpdateProbe: UpdateDriver {
  var calls: [String] = []
  var automatic = false
  var canCheck = true
  func start() throws { calls.append("start") }
  func checkInBackground() { calls.append("background") }
  func check() { calls.append("interactive") }
}

@MainActor @Test func launchChecksOnceWithoutTurningOnPeriodicDownloads() throws {
  let updates = AppUpdates()
  let probe = UpdateProbe()
  try updates.start(probe)
  try updates.start(probe)
  #expect(probe.calls == ["start", "background"])
  #expect(!probe.automatic)
}

@MainActor @Test func periodicUpdateChecksAreAnIndependentPerAppChoice() throws {
  let updates = AppUpdates()
  let probe = UpdateProbe()
  try updates.start(probe)
  #expect(try updates.perform(.automatic(true))["automatic"] as? Bool == true)
  #expect(probe.automatic)
  #expect(try updates.perform(.status)["automatic"] as? Bool == true)
  #expect(try updates.perform(.automatic(false))["automatic"] as? Bool == false)
  #expect(!probe.automatic)
  #expect(probe.calls == ["start", "background"])
}

@MainActor @Test func manualUpdateChecksShowUIOnlyWhenSparkleCanCheck() throws {
  let updates = AppUpdates()
  let probe = UpdateProbe()
  try updates.start(probe)
  #expect(try updates.perform(.check)["accepted"] as? Bool == true)
  probe.canCheck = false
  #expect(throws: CommandError.self) { try updates.perform(.check) }
  #expect(probe.calls == ["start", "background", "interactive"])
}

@Test func allFourAppsExposeTheSameUpdateActionsWithoutAcceptingFeedURLs() throws {
  for domain in ["app", "browser", "voice", "terminal"] {
    for verb in ["status", "check", "automatic"] {
      let name = domain + ".update." + verb
      let extra = verb == "automatic" ? ["true"] : []
      let request = try Client.request([domain, "update", verb] + extra)
      #expect(try Wire.decode(request)["method"] as? String == name)
      let tool = domain + "_update_" + verb
      let arguments = verb == "automatic" ? #"{"enabled":true}"# : "{}"
      let call = """
        {"jsonrpc":"2.0","id":9,"method":"tools/call",
        "params":{"name":"\(tool)","arguments":\(arguments)}}
        """
      var received: [[String]] = []
      let reply = Wire.reply(call, mcp: true) {
        received.append($0)
        return ["ok": true]
      }
      #expect(reply?.contains("error") == false)
      #expect(received == [[name] + extra])
      #expect(throws: CommandError.self) { try Client.request([name, "https://example.org"]) }
    }
  }
}

@MainActor @Test func aBuildWithoutAnUpdaterDoesNotSendChecksOrAcceptSettings() throws {
  let updates = AppUpdates()
  #expect(try updates.perform(.status)["available"] as? Bool == false)
  #expect(throws: CommandError.self) { try updates.perform(.check) }
  #expect(throws: CommandError.self) { try updates.perform(.automatic(true)) }
}

@Test func updatesBelongToTheTerminalAppWithoutRequiringAnActiveShell() {
  for method in ["terminal.update.status", "terminal.update.check", "terminal.update.automatic"] {
    #expect(!TerminalLaunch.requiresFocus(method))
  }
  #expect(TerminalLaunch.requiresFocus("terminal.update.unknown"))
  #expect(TerminalLaunch.requiresFocus("terminal.copy"))
}

@MainActor @Test func updateMenuReflectsCLIChangesWithoutAssigningShortcuts() throws {
  let menu = NSMenu()
  let updates = AppUpdates()
  let probe = UpdateProbe()
  updates.addItems(to: menu, text: { $0 })
  #expect(menu.items.isEmpty)
  try updates.start(probe)
  updates.addItems(to: menu, text: { "local " + $0 })
  try #require(menu.items.count == 2)
  let check = menu.items[0]
  let daily = menu.items[1]
  #expect(menu.items.map(\.title) == ["local Check for Updates…", "local Check Daily for Updates"])
  #expect(menu.items.allSatisfy { $0.keyEquivalent.isEmpty })
  let validation = try #require(daily.target as? NSMenuItemValidation)
  #expect(validation.validateMenuItem(daily))
  #expect(daily.state == .off)
  _ = try updates.perform(.automatic(true))
  #expect(validation.validateMenuItem(daily))
  #expect(daily.state == .on)
  _ = daily.target?.perform(daily.action, with: daily)
  #expect(!probe.automatic)
  _ = check.target?.perform(check.action, with: check)
  #expect(probe.calls == ["start", "background", "interactive"])
  probe.canCheck = false
  let manual = try #require(check.target as? NSMenuItemValidation)
  #expect(!manual.validateMenuItem(check))
}
