import Foundation
import HyprIPC
import Testing

@testable import HyprMacKit

@Test func anOlderRunningProcessWinsOverTheNextInstalledVersion() throws {
  let fixture = try ToolFixture()
  try fixture.install(.avatar, catalog: sampleCatalog([sampleTool()]))
  let discovery = ToolDiscovery(session: fixture.session) { $0 == .avatar ? [123] : [] }
  let commands = discovery.commands()
  #expect(commands.count == 37)
  #expect(!commands.contains { $0.name == "avatar.light.fade" })
}

@Test func terminalDiscoveryUsesOnlyTheUniqueKnownRunningProcess() throws {
  let fixture = try ToolFixture()
  let directory = Endpoint.terminal(456).directory(session: fixture.session)
  let server = try LocalServer(directory: directory, temporary: true) { line in
    let actions = [Action("terminal.demo", [], "A new terminal tool")]
    return Wire.reply(line, commands: actions, app: .terminal) { _ in [:] }
  }
  defer { server.stop() }
  let unique = ToolDiscovery(session: fixture.session) { $0 == .terminal ? [456] : [] }
  #expect(unique.commands().map(\.name) == ["terminal.demo"])
  let ambiguous = ToolDiscovery(session: fixture.session) { $0 == .terminal ? [456, 457] : [] }
  #expect(ambiguous.commands().isEmpty)
  #expect(TerminalLaunch.requiresFocus("terminal.demo"))
}

@Test func anInstalledTerminalKeepsItsCatalogAlongsideADevelopmentBuild() throws {
  let fixture = try ToolFixture()
  let directory = Endpoint.terminal(456).directory(session: fixture.session)
  let server = try LocalServer(directory: directory, temporary: true) { line in
    Wire.reply(line, commands: [Action("terminal.demo", [], "Demo")], app: .terminal) { _ in [:] }
  }
  defer { server.stop() }
  let discovery = ToolDiscovery(
    session: fixture.session, processes: { $0 == .terminal ? [457, 456] : [] },
    installedTerminal: { 456 })
  #expect(discovery.commands().map(\.name) == ["terminal.demo"])
  #expect(try discovery.commands(for: "terminal").map(\.name) == ["terminal.demo"])
}

@Test func existingSessionsWithoutTestInstallationsKeepTheirStaticCommandSet() {
  let discovery = ToolDiscovery(session: UUID())
  #expect(discovery.commands().map(\.name) == Command.all.map(\.name))
}

@Test func anInterruptedServerDoesNotPublishTheInstalledUpgrade() throws {
  let fixture = try ToolFixture()
  try fixture.install(.avatar, catalog: sampleCatalog([sampleTool()]))
  let discovery = ToolDiscovery(session: fixture.session)
  let directory = Endpoint.avatar.directory(session: fixture.session)
  let server = try LocalServer(directory: directory) { _ in nil }
  defer { server.stop() }
  #expect(discovery.commands().isEmpty)
  server.stop()
  #expect(discovery.commands().map(\.name) == ["avatar.light.fade"])
}

@Test func silentPeersShareAShortDeadlineAndDoNotHideAResponsiveApp() throws {
  let fixture = try ToolFixture()
  let stall = DispatchGroup()
  stall.enter()
  defer { stall.leave() }
  let blocked: [Endpoint] = [.desktop, .browser, .terminal(getpid()), .voice]
  let servers = try blocked.map { endpoint in
    try LocalServer(directory: endpoint.directory(session: fixture.session)) { _ in
      _ = stall.wait(timeout: .now() + 1)
      return nil
    }
  }
  defer { for server in servers { server.stop() } }
  let server = try LocalServer(directory: Endpoint.avatar.directory(session: fixture.session)) {
    Wire.reply($0, commands: ToolApp.avatar.actions, app: .avatar) { _ in [:] }
  }
  defer { server.stop() }
  let start = ContinuousClock.now
  let actions = ToolDiscovery(session: fixture.session).commands()
  #expect(start.duration(to: .now) < .milliseconds(750))
  #expect(actions.map(\.name).contains("avatar.display.set"))
}

/// Nested concurrentPerform has limited parallelism even on a machine with many cores.
@Test func discoveryReachesTheResponsiveAppWhenTheCallerHasLimitedParallelism() {
  let width = max(4, ProcessInfo.processInfo.activeProcessorCount)
  DispatchQueue.concurrentPerform(iterations: width) { index in
    guard index == 0 else { return }
    do {
      try silentPeersShareAShortDeadlineAndDoNotHideAResponsiveApp()
    } catch {
      Issue.record(error)
    }
  }
}

@Test func discoveryNeverFollowsARedirectedSocket() throws {
  let fixture = try ToolFixture()
  let directory = Endpoint.avatar.directory(session: fixture.session)
  let other = fixture.applications.appending(path: "other")
  let server = try LocalServer(directory: other) { _ in
    Issue.record("The private endpoint was redirected")
    return nil
  }
  defer { server.stop() }
  let manager = FileManager.default
  try manager.createSymbolicLink(at: directory, withDestinationURL: other)
  let discovery = ToolDiscovery(session: fixture.session)
  #expect(discovery.commands().isEmpty)
  try manager.removeItem(at: directory)
  try manager.createDirectory(
    at: directory, withIntermediateDirectories: false, attributes: [.posixPermissions: 0o700])
  try manager.createSymbolicLink(
    at: directory.appending(path: "control.sock"),
    withDestinationURL: other.appending(path: "control.sock"))
  #expect(discovery.commands().isEmpty)
}

@Test func invalidCatalogResponsesNeverEnableLegacyTools() throws {
  let fixture = try ToolFixture()
  let directory = Endpoint.avatar.directory(session: fixture.session)
  let error: Message = ["code": -32601, "message": "Unknown method"]
  let replies: [Message] = [
    ["jsonrpc": "2.0", "id": true, "error": error],
    ["jsonrpc": "2.0", "id": 2, "error": error],
    ["jsonrpc": "2.0", "id": 1, "error": error, "result": [:]],
    ["id": 1, "error": error],
    ["jsonrpc": "2.0", "id": 1, "result": ToolApp.voice.catalog(VoiceCommand.actions)],
  ]
  for reply in replies {
    let response = try Wire.encode(reply)
    let server = try LocalServer(directory: directory) { _ in response }
    defer { server.stop() }
    #expect(ToolDiscovery(session: fixture.session).commands().isEmpty)
  }
}

@Test func anOlderRunningAvatarKeepsItsOwnBuiltInActions() throws {
  let fixture = try ToolFixture()
  let directory = Endpoint.avatar.directory(session: fixture.session)
  let server = try LocalServer(directory: directory) { line in
    Wire.reply(line, commands: []) { _ in
      Issue.record("An old app should answer method not found")
      return [:]
    }
  }
  defer { server.stop() }
  let tools = ToolDiscovery(session: fixture.session).commands()
  #expect(tools.count == 37)
  #expect(tools.allSatisfy { $0.tool.hasPrefix("avatar_") })
}

@Test func discoveryAsksTheRunningBuildForItsToolsWithoutReadingState() throws {
  let fixture = try ToolFixture()
  let directory = Endpoint.avatar.directory(session: fixture.session)
  let server = try LocalServer(directory: directory) { line in
    guard let message = try? Wire.decode(line),
      message["method"] as? String == "tools/catalog",
      (message["params"] as? Message)?.isEmpty == true
    else {
      Issue.record("Only metadata may be requested")
      return nil
    }
    return try? Wire.encode([
      "jsonrpc": "2.0", "id": 1,
      "result": [
        "version": 1, "bundleIdentifier": "de.frankhildebrandt.HyprAvatar",
        "commands": [sampleTool()],
      ] as Message,
    ])
  }
  defer { server.stop() }
  let discovery = ToolDiscovery(session: fixture.session)
  #expect(discovery.commands().map(\.name) == ["avatar.light.fade"])
}
