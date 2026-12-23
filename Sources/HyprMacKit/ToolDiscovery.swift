import AppKit
import HyprIPC
import Synchronization

struct ToolDiscovery: Sendable {
  let session: UUID?
  let catalogs = ToolCatalogCache()
  private let apps: [ToolApp]
  private let processes: @Sendable (ToolApp) -> [pid_t]

  init(environment: [String: String], apps: [ToolApp] = ToolApp.allCases) throws {
    let token = environment["HYPRMAC_TEST_SESSION"]
    let session = token.flatMap(UUID.init(uuidString:))
    guard token == nil || session != nil else { throw CommandError("Invalid test session") }
    self.init(session: session, apps: apps)
  }

  init(
    session: UUID?, apps: [ToolApp] = ToolApp.allCases,
    processes: (@Sendable (ToolApp) -> [pid_t])? = nil
  ) {
    self.session = session
    self.apps = ToolApp.allCases.filter(apps.contains)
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
    if staticTestSession { return apps.flatMap(\.actions) }
    let results = Mutex([ToolApp: [Command]]())
    let group = DispatchGroup()
    let deadline = ContinuousClock.now + .milliseconds(250)
    for app in apps {
      DispatchQueue(label: "HyprMac.discovery." + app.rawValue).async(group: group) {
        let actions = running(app, until: deadline) ?? installed(app)
        results.withLock { $0[app] = actions }
      }
    }
    group.wait()
    return results.withLock { entries in apps.flatMap { entries[$0] ?? [] } }
  }

  private func running(_ app: ToolApp, until deadline: ContinuousClock.Instant) -> [Command]? {
    let terminals = app == .terminal ? processes(app) : []
    guard terminals.count <= 1 else { return [] }
    let pid = terminals.first ?? (session == nil ? nil : getpid())
    guard let endpoint = app.endpoint(terminalPID: pid) else { return nil }
    let request = #"{"jsonrpc":"2.0","id":1,"method":"tools/catalog","params":{}}"#
    let line: String
    do {
      line = try endpoint.call(request, session: session, deadline: deadline)
    } catch let error as CommandError where error.unavailable {
      let running = app == .terminal ? !terminals.isEmpty : !processes(app).isEmpty
      return running ? app.actions : nil
    } catch {
      return []
    }
    guard line.utf8.count <= ToolApp.catalogLimit else { return [] }
    return (try? catalogs.read(app, .reply(Data(line.utf8))) { try app.readReply(line) }) ?? []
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
