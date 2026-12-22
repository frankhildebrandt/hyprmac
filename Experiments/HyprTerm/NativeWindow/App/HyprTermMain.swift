import AppKit
import QuartzCore
import TerminalWindow

@main @MainActor enum HyprTermMain {
  private static var interactive: TerminalApplication?

  static func main() {
    let start = CACurrentMediaTime()
    guard let mode = Launch(arguments: Array(CommandLine.arguments.dropFirst())) else {
      exit(EX_USAGE)
    }
    UserDefaults.standard.register(defaults: mode.inputDefaults)
    let app = NSApplication.shared
    NSWindow.allowsAutomaticWindowTabbing = false
    switch mode {
    case .smoke:
      alarm(10)
      app.setActivationPolicy(.accessory)
      Task { await runVisibleProbe(start: start) }
    case .interactive, .awaitWindow:
      if mode.redirectIfRunning() { break }
      app.setActivationPolicy(.regular)
      SparkleUpdates.startIfAvailable()
      interactive = TerminalApplication(mode: mode)
      app.delegate = interactive
    }
    app.run()
  }
}
