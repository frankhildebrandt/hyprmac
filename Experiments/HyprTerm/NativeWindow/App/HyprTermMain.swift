import AppKit
import QuartzCore
import TerminalWindow

@main @MainActor enum HyprTermMain {
  static func main() {
    let start = CACurrentMediaTime()
    guard Launch(arguments: Array(CommandLine.arguments.dropFirst())) == .smoke else {
      exit(EX_USAGE)
    }
    alarm(10)
    let app = NSApplication.shared
    app.setActivationPolicy(.accessory)
    NSWindow.allowsAutomaticWindowTabbing = false
    Task { await runVisibleProbe(start: start) }
    app.run()
  }
}
