import AppKit
import QuartzCore
import TerminalWindow

@main @MainActor enum HyprTermMain {
  private static var interactive: InteractiveWindow?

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
    case .interactive:
      app.setActivationPolicy(.regular)
      DispatchQueue.global(qos: .userInitiated).async {
        let home = FileManager.default.homeDirectoryForCurrentUser
        let shell = PTYProgram.shell(home: home)
        let settings = WindowSettings(config: home.appending(path: ".config/hyprterm/config.lua"))
        DispatchQueue.main.async {
          let controller = InteractiveWindow(settings: settings)
          interactive = controller
          controller.show(shell: shell)
        }
      }
    }
    app.run()
  }
}
