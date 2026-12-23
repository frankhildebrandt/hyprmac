import AppKit
import HyprIPC
import Synchronization

struct ToolDiscovery {
  let session: UUID?
  private let processes: @Sendable (ToolApp) -> [pid_t]

  init(environment: [String: String]) throws {
    let token = environment["HYPRMAC_TEST_SESSION"]
    let session = token.flatMap(UUID.init(uuidString:))
    guard token == nil || session != nil else { throw CommandError("Invalid test session") }
    self.init(session: session)
  }

  init(session: UUID?, processes: (@Sendable (ToolApp) -> [pid_t])? = nil) {
    self.session = session
    self.processes =
      processes ?? { app in
        guard session == nil else { return [] }
        return NSRunningApplication.runningApplications(withBundleIdentifier: app.bundleIdentifier)
          .filter { !$0.isTerminated && $0.bundleIdentifier == app.bundleIdentifier }
          .map(\.processIdentifier)
      }
  }

  func commands() -> [Command] {
    if staticTestSession { return Command.all }
    let apps = ToolApp.allCases
    let results = Mutex([ToolApp: [Command]]())
    let deadline = ContinuousClock.now + .milliseconds(250)
    DispatchQueue.concurrentPerform(iterations: apps.count) { index in
      let app = apps[index]
      let actions = running(app, until: deadline) ?? installed(app)
      results.withLock { $0[app] = actions }
    }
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
    guard line.utf8.count <= ToolApp.catalogLimit, let response = try? Wire.decode(line),
      response.count == 3, response["jsonrpc"] as? String == "2.0",
      let id = response["id"] as? NSNumber, CFGetTypeID(id) != CFBooleanGetTypeID(), id == 1
    else { return [] }
    if let error = response["error"] as? Message, error["code"] as? Int == -32601 {
      return app.actions
    }
    guard let catalog = response["result"] as? Message else { return [] }
    return (try? app.readCatalog(catalog)) ?? []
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
