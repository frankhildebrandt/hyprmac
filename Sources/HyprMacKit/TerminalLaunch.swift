import AppKit
import HyprIPC

@MainActor struct TerminalLaunch {
  private nonisolated static let installed = URL(
    filePath: "/Applications/HyprTerm.app", directoryHint: .isDirectory)
  private nonisolated static let bundleID = "de.frankhildebrandt.HyprTerm.experiment"
  let configuration = NSWorkspace.OpenConfiguration()

  nonisolated static func installedPID(
    _ pid: pid_t, session: UUID?, url: URL?, identifier: String?
  ) throws -> pid_t {
    guard session == nil, pid > 0, url?.path == installed.path, identifier == bundleID else {
      throw CommandError("No active HyprTerm window")
    }
    return pid
  }

  nonisolated static func requiresFocus(_ method: String) -> Bool {
    !["terminal.session.list", "terminal.session.show", "terminal.session.activate"].contains(
      method)
  }

  nonisolated static func targetPID(for method: String) throws -> pid_t {
    if requiresFocus(method) { return try activePID() }
    let candidates = NSRunningApplication.runningApplications(withBundleIdentifier: bundleID)
      .filter {
        $0.isFinishedLaunching && !$0.isTerminated && $0.activationPolicy == .regular
          && $0.bundleURL?.path == installed.path
      }
    guard candidates.count == 1, let app = candidates.first else {
      throw CommandError("No unique running HyprTerm app")
    }
    return try installedPID(
      app.processIdentifier, session: nil, url: app.bundleURL, identifier: app.bundleIdentifier)
  }

  nonisolated static func activePID(session: UUID? = nil) throws -> pid_t {
    guard let app = NSWorkspace.shared.frontmostApplication, app.isActive, app.isFinishedLaunching
    else { throw CommandError("No active HyprTerm window") }
    return try installedPID(
      app.processIdentifier, session: session, url: app.bundleURL, identifier: app.bundleIdentifier)
  }

  init(session: UUID?, identifier: (URL) -> String? = { Bundle(url: $0)?.bundleIdentifier }) throws
  {
    guard session == nil else { throw CommandError("HyprTerm is disabled in test sessions") }
    guard identifier(Self.installed) == Self.bundleID else {
      throw CommandError("Install HyprTerm at /Applications/HyprTerm.app")
    }
    configuration.createsNewApplicationInstance = false
    configuration.arguments = TerminalWindowCommand.launchArguments
  }

  func openWindow() async throws {
    let app = try await NSWorkspace.shared.openApplication(
      at: Self.installed, configuration: configuration)
    let pid = try Self.installedPID(
      app.processIdentifier, session: nil, url: app.bundleURL, identifier: app.bundleIdentifier)
    try await TerminalWindowCommand.new.send(to: pid)
  }
}
