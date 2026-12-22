import AppKit
import HyprBrowserControl

@MainActor enum BrowserBinding {
  /// Only retry a connection that failed before sending any command.
  static func send(
    _ args: [String], session: UUID?, launch: @MainActor () async throws -> Void
  ) async throws {
    let activatesWindow = args.first == BrowserCommand.activate.rawValue
    for attempt in 0...25 {
      do {
        try await Task.detached { _ = try Client.call(args, session: session) }.value
        return
      } catch let error as CommandError {
        guard error.unavailable, activatesWindow, args[1] != "current", attempt < 25
        else { throw error }
        if attempt == 0 { try await launch() }
        try await Task.sleep(for: .milliseconds(100))
      }
    }
  }

  static func launch() async throws {
    let bundle = "de.frankhildebrandt.HyprBrowser"
    guard Paths.test == nil,
      let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundle)
    else { throw CommandError("HyprBrowser is not installed") }
    let options = NSWorkspace.OpenConfiguration()
    options.activates = false
    options.arguments = ["--await-activation"]
    _ = try await NSWorkspace.shared.openApplication(at: url, configuration: options)
  }
}
