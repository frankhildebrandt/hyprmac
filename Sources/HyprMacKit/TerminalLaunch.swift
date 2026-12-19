import AppKit

@MainActor struct TerminalLaunch {
  private static let installed = URL(
    filePath: "/Applications/HyprTerm.app", directoryHint: .isDirectory)
  private static let bundleID = "de.frankhildebrandt.HyprTerm.experiment"
  var url: URL { Self.installed }
  let configuration = NSWorkspace.OpenConfiguration()

  /// Each prototype instance owns one window. A normal quit uses its own job check and alert.
  static func requestClose(
    session: UUID?, url: URL?, identifier: String?, quit: () -> Bool
  ) throws {
    guard session == nil, url?.path == installed.path, identifier == bundleID else {
      throw CommandError("No active HyprTerm window")
    }
    guard quit() else { throw CommandError("Cannot request HyprTerm closure") }
  }

  init(session: UUID?, identifier: (URL) -> String? = { Bundle(url: $0)?.bundleIdentifier }) throws
  {
    guard session == nil else { throw CommandError("HyprTerm is disabled in test sessions") }
    guard identifier(url) == Self.bundleID else {
      throw CommandError("Install HyprTerm at /Applications/HyprTerm.app")
    }
    // The prototype owns exactly one window and one PTY per process.
    configuration.createsNewApplicationInstance = true
  }
}
