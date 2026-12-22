import AppKit
import HyprAvatarControl
import HyprBrowserControl

/// Shortcuts that belong to another app. Activating a window may launch that app first.
@MainActor enum AppBinding {
  /// Only retry a connection that failed before sending any command.
  static func send(
    _ args: [String], session: UUID?, launch: @MainActor () async throws -> Void
  ) async throws {
    for attempt in 0...25 {
      do {
        try await Task.detached { _ = try Client.call(args, session: session) }.value
        return
      } catch let error as CommandError {
        guard error.unavailable, activatesApp(args), attempt < 25 else { throw error }
        if attempt == 0 { try await launch() }
        try await Task.sleep(for: .milliseconds(100))
      }
    }
  }

  private static func activatesApp(_ args: [String]) -> Bool {
    args == [AvatarCommand.activate.rawValue]
      || (args.first == BrowserCommand.activate.rawValue && args[1] != "current")
  }

  static func launch(_ app: String) async throws {
    guard Paths.test == nil,
      let url = NSWorkspace.shared.urlForApplication(
        withBundleIdentifier: "de.frankhildebrandt." + app)
    else { throw CommandError(app + " is not installed") }
    let options = NSWorkspace.OpenConfiguration()
    options.activates = false
    options.arguments = ["--await-activation"]
    _ = try await NSWorkspace.shared.openApplication(at: url, configuration: options)
  }
}
