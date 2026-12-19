import AppKit
import TerminalWindow

/// The app owns the process socket. Each window owns its shell, editor and appearance.
@MainActor final class TerminalApplication: NSObject, NSApplicationDelegate {
  private let mode: Launch
  private let group = TerminalWindows<InteractiveWindow>()
  private let loader = DispatchQueue(label: "HyprTerm.launch", qos: .userInitiated)
  private var control: TerminalControl?

  init(mode: Launch) {
    self.mode = mode
  }

  func applicationDidFinishLaunching(_ notification: Notification) {
    do {
      control = try TerminalControl(
        window: { [weak self] command in
          guard let self else { return false }
          switch command {
          case .new: return openWindow()
          case .close: return group.closeFocused()
          }
        },
        view: { [weak self] command in
          guard let window = self?.group.focused, !window.failed else { return false }
          try window.preferences.perform(command, open: window.appearance.show)
          return true
        },
        request: { [weak self] command in
          guard let window = self?.group.focused, !window.failed else { return false }
          return window.alerts.request(command)
        })
    } catch { NSLog("HyprTerm control unavailable: %@", error.localizedDescription) }
    if mode == .interactive {
      openWindow()
    } else {
      DispatchQueue.main.asyncAfter(deadline: .now() + 10) { [weak self] in
        if self?.group.isEmpty == true { NSApp.terminate(nil) }
      }
    }
  }

  @discardableResult func openWindow() -> Bool {
    guard group.beginOpening() else { return false }
    loader.async {
      let home = FileManager.default.homeDirectoryForCurrentUser
      let shell = PTYProgram.shell(home: home)
      let settings = WindowSettings(config: home.appending(path: ".config/hyprterm/config.lua"))
      DispatchQueue.main.async {
        let window = InteractiveWindow(settings: settings, application: self)
        let previous = self.group.focused ?? self.group.windows.last
        self.group.opened(window)
        window.show(shell: shell, after: previous)
      }
    }
    return true
  }

  func focused(_ window: InteractiveWindow) {
    for other in group.windows where other !== window { other.appearance.dismiss() }
    if NSApp.mainMenu !== window.menu { NSApp.mainMenu = window.menu }
  }

  func closed(_ window: InteractiveWindow) {
    group.closed(window)
    if group.isEmpty { NSApp.terminate(nil) }
  }

  func keptOpen(_ window: InteractiveWindow) { group.keptOpen(window) }

  func applicationShouldOpenUntitledFile(_ sender: NSApplication) -> Bool { false }

  func applicationDidBecomeActive(_ notification: Notification) {
    for window in group.windows { window.refreshTiling() }
  }

  func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
    group.requestQuit() ? .terminateNow : .terminateCancel
  }

  func applicationWillTerminate(_ notification: Notification) { control?.stop() }
}
