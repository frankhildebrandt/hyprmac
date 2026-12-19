import AppKit

@MainActor struct TerminalLaunch {
  let url = URL(filePath: "/Applications/HyprTerm.app", directoryHint: .isDirectory)
  let configuration = NSWorkspace.OpenConfiguration()

  init(session: UUID?, identifier: (URL) -> String? = { Bundle(url: $0)?.bundleIdentifier }) throws
  {
    guard session == nil else { throw CommandError("HyprTerm is disabled in test sessions") }
    guard identifier(url) == "de.frankhildebrandt.HyprTerm.experiment" else {
      throw CommandError("Install HyprTerm at /Applications/HyprTerm.app")
    }
    // The prototype owns exactly one window and one PTY per process.
    configuration.createsNewApplicationInstance = true
  }
}
