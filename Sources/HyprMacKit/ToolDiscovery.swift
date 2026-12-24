import AppKit
import HyprIPC
import Synchronization

struct ToolDiscovery: Sendable {
  let session: UUID?
  let catalogs = ToolCatalogCache()
  private let apps: [ToolApp]
  private let processes: @Sendable (ToolApp) -> [pid_t]
  private let installedTerminal: @Sendable () throws -> pid_t?
  private let builtIns: @Sendable (ToolApp) -> [Command]

  init(environment: [String: String], apps: [ToolApp] = ToolApp.allCases) throws {
    let token = environment["HYPRMAC_TEST_SESSION"]
    let session = token.flatMap(UUID.init(uuidString:))
    guard token == nil || session != nil else { throw CommandError("Invalid test session") }
    self.init(session: session, apps: apps)
  }

  init(
    session: UUID?, apps: [ToolApp] = ToolApp.allCases,
    processes: (@Sendable (ToolApp) -> [pid_t])? = nil,
    installedTerminal: (@Sendable () throws -> pid_t?)? = nil,
    builtIns: @escaping @Sendable (ToolApp) -> [Command] = { $0.actions }
  ) {
    self.session = session
    self.apps = ToolApp.allCases.filter(apps.contains)
    self.builtIns = builtIns
    self.installedTerminal =
      installedTerminal ?? {
        try session == nil ? TerminalLaunch.runningPID() : nil
      }
    self.processes =
      processes ?? { app in
        guard session == nil else { return [] }
        return NSRunningApplication.runningApplications(withBundleIdentifier: app.bundleIdentifier)
          .filter { !$0.isTerminated && $0.bundleIdentifier == app.bundleIdentifier }
          .map(\.processIdentifier)
      }
  }

  /// Each blocking socket gets its own queue so a silent peer cannot starve the next app.
  func commands() -> [Command] {
    if staticTestSession { return apps.flatMap(builtIns) }
    let results = Mutex([ToolApp: [Command]]())
    let group = DispatchGroup()
    let deadline = ContinuousClock.now + .milliseconds(250)
    for app in apps {
      DispatchQueue(label: "HyprMac.discovery." + app.rawValue).async(group: group) {
        let actions = (try? commands(app, until: deadline)) ?? []
        results.withLock { $0[app] = actions }
      }
    }
    group.wait()
    return results.withLock { entries in apps.flatMap { entries[$0] ?? [] } }
  }

  func commands(for domain: Substring) throws -> [Command] {
    guard let app = ToolApp(domain: domain), apps.contains(app) else { return [] }
    if staticTestSession { return builtIns(app) }
    return try commands(app, until: .now + .seconds(5))
  }

  private func commands(_ app: ToolApp, until deadline: ContinuousClock.Instant) throws -> [Command]
  {
    let terminals = app == .terminal ? processes(app) : []
    let pid: pid_t?
    if terminals.count > 1 {
      guard let installed = try? installedTerminal(), terminals.contains(installed) else {
        return []
      }
      pid = installed
    } else {
      pid = terminals.first ?? (session == nil ? nil : getpid())
    }
    guard let endpoint = app.endpoint(terminalPID: pid) else { return installed(app) }
    let request = #"{"jsonrpc":"2.0","id":1,"method":"tools/catalog","params":{}}"#
    let line: String
    do {
      line = try endpoint.call(request, session: session, deadline: deadline)
    } catch let error as CommandError where error.unavailable {
      let running = app == .terminal ? !terminals.isEmpty : !processes(app).isEmpty
      return running ? legacyCommands(app) : installed(app)
    }
    guard line.utf8.count <= ToolApp.catalogLimit else { return [] }
    return
      (try? catalogs.read(app, .reply(Data(line.utf8))) {
        try app.readReply(line) ?? legacyCommands(app)
      }) ?? []
  }

  /// New commands require a catalog. Keep pre-catalog definitions shared with the host.
  private static let catalogOnly: Set<String> = [
    "action.run", "app.open", "launcher.list", "launcher.show", "window.activate",
    "workspace.clear_apps", "workspace.set_apps",
    "avatar.console", "avatar.microphone", "avatar.voice.list", "avatar.voice.set",
    "voice.context", "voice.dictionary", "voice.reset_usage",
    "voice.word.favorite", "voice.word.remove", "voice.word.set",
  ]

  func legacyCommands(_ app: ToolApp) -> [Command] {
    builtIns(app).filter { !Self.catalogOnly.contains($0.name) }
  }
}

extension ToolApp {
  func endpoint(terminalPID: pid_t?) -> Endpoint? {
    switch self {
    case .desktop: .desktop
    case .browser: .browser
    case .terminal: terminalPID.flatMap { $0 > 0 ? .terminal($0) : nil }
    case .voice: .voice
    case .avatar: .avatar
    }
  }
}
