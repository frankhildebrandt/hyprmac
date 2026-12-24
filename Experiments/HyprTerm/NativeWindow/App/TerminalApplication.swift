import AppKit
import HyprIPC
import TerminalWindow

/// The app owns the process socket. Each window owns its program, editor and appearance.
@MainActor final class TerminalApplication: NSObject, NSApplicationDelegate {
  private let mode: Launch
  private let group = TerminalWindows<InteractiveWindow>()
  private let picker = SessionPresentation()
  private let loader = DispatchQueue(label: "HyprTerm.launch", qos: .userInitiated)
  private var control: TerminalControl?
  private var configNotice = ConfigNotice()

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
          case .tool(let tool): return openWindow(tool: tool.name)
          case .close: return cancelPicker() || group.closeFocused()
          }
        },
        sessions: { [weak self] command in self?.perform(command) },
        scroll: { [weak self] command in
          self?.picker.isOpen == false && self?.group.focused?.scroll(command) == true
        },
        view: { [weak self] command in
          guard self?.picker.isOpen == false, let window = self?.group.focused, !window.failed
          else { return false }
          try window.preferences.perform(command, open: window.appearance.show)
          return true
        },
        request: { [weak self] command in
          guard self?.picker.isOpen == false, let window = self?.group.focused, !window.failed
          else { return false }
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

  @discardableResult func openWindow(tool name: String? = nil) -> Bool {
    guard group.beginOpening() else { return false }
    picker.dismiss()
    loader.async {
      let home = FileManager.default.homeDirectoryForCurrentUser
      let settings = WindowSettings(config: home.appending(path: ".config/hyprterm/config.lua"))
      let launch = settings.launch(tool: name, home: home)
      DispatchQueue.main.async {
        let previous = self.group.focused ?? self.group.windows.last
        let window = self.group.finishOpening(for: launch.tool) {
          guard launch.program != nil else {
            TerminalAlerts.cannotLaunchTool(settings)
            return nil
          }
          return InteractiveWindow(settings: settings, application: self)
        }
        let problem = self.configNotice.next(settings.configError)
        if let window, let program = launch.program {
          window.show(program: program, after: previous)
          if let problem { window.alerts.showConfigError(problem) }
        } else if self.group.isEmpty {
          NSApp.terminate(nil)
        }
      }
    }
    return true
  }

  func perform(_ command: TerminalSessionCommand) -> TerminalControl.SessionReply? {
    if command != .show && command != .list { picker.dismiss() }
    return group.perform(command) { picker.show(group) }
  }

  func cancelPicker() -> Bool {
    guard picker.isOpen else { return false }
    picker.dismiss()
    return true
  }

  func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
    guard group.shouldShowPickerOnReopen else { return true }
    _ = perform(.show)
    return false
  }

  func applicationDidResignActive(_ notification: Notification) { picker.dismiss() }

  func focused(_ window: InteractiveWindow) {
    group.didFocus(window)
    if !picker.isOwner(window) { picker.dismiss() }
    for other in group.windows where other !== window { other.appearance.dismiss() }
    if NSApp.mainMenu !== window.menu { NSApp.mainMenu = window.menu }
  }

  func closed(_ window: InteractiveWindow) {
    if let id = group.id(for: window) {
      picker.removed(window, id: id)
    }
    group.closed(window)
    if group.isEmpty {
      picker.dismiss()
      NSApp.terminate(nil)
    }
  }

  func keptOpen(_ window: InteractiveWindow) { group.keptOpen(window) }

  func applicationShouldOpenUntitledFile(_ sender: NSApplication) -> Bool { false }

  func applicationDidBecomeActive(_ notification: Notification) {
    for window in group.windows { window.refreshTiling() }
  }

  func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
    picker.dismiss()
    return group.requestQuit() ? .terminateNow : .terminateCancel
  }

  func applicationWillTerminate(_ notification: Notification) { control?.stop() }
}
